import 'dart:io';

import 'package:photo_manager/photo_manager.dart';
import 'package:share_plus/share_plus.dart';

import '../models/recoverable_item.dart';
import '../models/recovery_result.dart';
import 'android_trash_channel.dart';

/// Executes recovery actions on [RecoverableItem]s.
///
/// Honesty invariants:
/// - Restore-from-trash uses the OS consent flow (Android createTrashRequest);
///   it CANNOT silently untrash. On iOS it returns a typed failure with
///   guidance (Photos > Recently Deleted), never a fake success.
/// - "Recovery" here means: OS trash restore, saving accessible media back to
///   the gallery, exporting copies to a user folder, or sharing. No undelete of
///   permanently deleted data is attempted or implied.
class RecoveryService {
  RecoveryService({AndroidTrashChannel? trashChannel})
      : _trashChannel = trashChannel ?? AndroidTrashChannel();

  final AndroidTrashChannel _trashChannel;

  /// Restores an item from the OS trash. Android only, via user consent.
  Future<RecoveryResult> restoreFromTrash(RecoverableItem item) async {
    if (!Platform.isAndroid) {
      return RecoveryResult.failure(
        item,
        'iOS does not expose an app-accessible trash. Open Photos > Albums > '
        'Recently Deleted to restore this item yourself.',
      );
    }
    if (item.source != RecoverySource.osTrash || item.filePath == null) {
      return RecoveryResult.failure(
        item,
        'This item is not in the OS trash, so there is nothing to restore.',
      );
    }
    final approved = await _trashChannel.requestUntrash(item.filePath!);
    if (approved) {
      return RecoveryResult.ok(
        item,
        message: 'Restored from trash with your approval.',
      );
    }
    return RecoveryResult.failure(
      item,
      'The restore was not confirmed. The system asks for your approval before '
      'moving media out of the trash.',
    );
  }

  /// Saves an accessible media file back into the gallery.
  Future<RecoveryResult> saveToGallery(RecoverableItem item) async {
    if (item.filePath == null) {
      return RecoveryResult.failure(
        item,
        'This item is already in the gallery; there is no file copy to save.',
      );
    }
    final file = File(item.filePath!);
    if (!await file.exists()) {
      return RecoveryResult.failure(
        item,
        'The source file is no longer accessible and cannot be saved.',
      );
    }
    try {
      final bytes = await file.readAsBytes();
      final name = file.uri.pathSegments.isNotEmpty
          ? file.uri.pathSegments.last
          : 'snaprescue_${DateTime.now().millisecondsSinceEpoch}';
      final AssetEntity? saved;
      if (item.type == MediaType.video) {
        saved = await PhotoManager.editor.saveVideo(file, title: name);
      } else {
        saved = await PhotoManager.editor.saveImage(bytes, filename: name);
      }
      if (saved == null) {
        return RecoveryResult.failure(
          item,
          'The gallery declined to save this item.',
        );
      }
      return RecoveryResult.ok(item, message: 'Saved a copy to your gallery.');
    } on Exception catch (e) {
      return RecoveryResult.failure(item, 'Could not save to gallery: $e');
    }
  }

  /// Exports copies of [items] into a user-granted folder.
  Future<RecoveryResult> exportToFolder(
    List<RecoverableItem> items,
    String folderUri,
  ) async {
    // Represented as a single aggregate result over the batch destination.
    final dir = Directory(folderUri);
    if (!await dir.exists()) {
      final placeholder = items.isNotEmpty
          ? items.first
          : RecoverableItem(
              id: 'export',
              type: MediaType.photo,
              source: RecoverySource.userFolder,
              filePath: folderUri,
              sizeBytes: 0,
              dateModified: DateTime.now(),
              isDeleted: false,
            );
      return RecoveryResult.failure(
        placeholder,
        'The destination folder is not accessible.',
      );
    }
    var copied = 0;
    for (final item in items) {
      if (item.filePath == null) continue;
      final src = File(item.filePath!);
      if (!await src.exists()) continue;
      final name = src.uri.pathSegments.isNotEmpty
          ? src.uri.pathSegments.last
          : 'item_${item.id}';
      await src.copy('${dir.path}${Platform.pathSeparator}$name');
      copied++;
    }
    final head = items.isNotEmpty
        ? items.first
        : RecoverableItem(
            id: 'export',
            type: MediaType.photo,
            source: RecoverySource.userFolder,
            filePath: folderUri,
            sizeBytes: 0,
            dateModified: DateTime.now(),
            isDeleted: false,
          );
    return RecoveryResult.ok(
      head,
      outputPath: dir.path,
      message: 'Exported $copied of ${items.length} item(s) to the folder.',
    );
  }

  /// Hands [items] to the OS share sheet.
  Future<void> shareItems(List<RecoverableItem> items) async {
    final paths = items
        .map((i) => i.filePath)
        .whereType<String>()
        .where((path) => File(path).existsSync())
        .map((path) => XFile(path))
        .toList();
    if (paths.isEmpty) return;
    await Share.shareXFiles(paths);
  }

  /// Recovers a batch, returning per-item results.
  Future<BatchResult> recoverBatch(
    List<RecoverableItem> items,
    RecoveryDestination dest,
  ) async {
    final results = <RecoveryResult>[];
    switch (dest) {
      case RecoveryDestination.trashRestore:
        for (final item in items) {
          results.add(await restoreFromTrash(item));
        }
        break;
      case RecoveryDestination.gallery:
        for (final item in items) {
          results.add(await saveToGallery(item));
        }
        break;
      case RecoveryDestination.share:
        await shareItems(items);
        for (final item in items) {
          results.add(RecoveryResult.ok(item, message: 'Shared.'));
        }
        break;
      case RecoveryDestination.folder:
        // Folder export needs a destination; callers should use
        // exportToFolder directly. Reported as a typed failure here.
        for (final item in items) {
          results.add(RecoveryResult.failure(
            item,
            'Choose a destination folder to export into.',
          ));
        }
        break;
    }
    return BatchResult(results: results, destination: dest);
  }
}
