import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';

import '../models/recoverable_item.dart';
import 'android_trash_channel.dart';

/// Thrown when a directory sweep is attempted on a path that is not on the
/// whitelist of app-accessible or user-granted locations.
class DirectoryNotAllowedException implements Exception {
  DirectoryNotAllowedException(this.path);
  final String path;
  @override
  String toString() =>
      'DirectoryNotAllowedException: "$path" is not an app-accessible or '
      'user-granted location. SnapRescue only reads directories the OS and '
      'the user have explicitly made available to it.';
}

/// The ONLY class permitted to touch photo_manager, the trash channel, or
/// dart:io filesystem primitives.
///
/// Security invariants (enforced, not aspirational):
/// - [sweepDirectory] throws [DirectoryNotAllowedException] for any path that
///   is not (a) an app-owned path_provider directory, or (b) a folder the user
///   explicitly granted this session. There is NO code path that reads
///   /data/data, another package's Android/data, or any root/su binary.
/// - No raw-disk / block-device access. No undelete or carving.
class MediaRepository {
  MediaRepository({AndroidTrashChannel? trashChannel})
      : _trashChannel = trashChannel ?? AndroidTrashChannel();

  final AndroidTrashChannel _trashChannel;

  /// Absolute, normalized directory paths that are safe to sweep. Populated
  /// lazily from path_provider plus any user-granted folders registered via
  /// [registerUserGrantedFolder].
  final Set<String> _allowedRoots = <String>{};
  final Set<String> _userGrantedRoots = <String>{};
  bool _rootsInitialized = false;

  /// Registers a folder the user explicitly granted (SAF / file_picker). Only
  /// registered folders (and app-owned path_provider dirs) may be swept.
  void registerUserGrantedFolder(String absolutePath) {
    _userGrantedRoots.add(p.normalize(absolutePath));
  }

  /// Streams gallery assets from the OS media store for the requested types.
  Stream<AssetEntity> enumerateGalleryAssets({
    required Set<MediaType> types,
  }) async* {
    final requestType = _requestTypeFor(types);
    if (requestType == RequestType.common && types.isEmpty) return;

    final paths = await PhotoManager.getAssetPathList(
      type: requestType,
      onlyAll: true,
    );
    if (paths.isEmpty) return;

    final album = paths.first;
    final total = await album.assetCountAsync;
    const pageSize = 100;
    for (var page = 0; page * pageSize < total; page++) {
      final assets = await album.getAssetListPaged(page: page, size: pageSize);
      for (final asset in assets) {
        yield asset;
      }
    }
  }

  /// Queries the OS trash bucket (Android 11+). Returns [] on iOS/unavailable.
  Future<List<RecoverableItem>> queryAndroidTrash() {
    return _trashChannel.queryTrashedMedia();
  }

  /// Streams files under [root] that pass the path whitelist.
  ///
  /// Throws [DirectoryNotAllowedException] synchronously (before iterating) if
  /// [root] is not on the whitelist.
  Stream<File> sweepDirectory(
    Directory root, {
    required bool recursive,
  }) async* {
    await _ensureRootsInitialized();
    final normalized = p.normalize(root.absolute.path);
    if (!_isAllowed(normalized)) {
      throw DirectoryNotAllowedException(normalized);
    }
    if (!await root.exists()) return;

    await for (final entity in root.list(recursive: recursive, followLinks: false)) {
      if (entity is File) {
        // Guard against symlink escapes: the resolved path must remain within
        // an allowed root.
        final entityPath = p.normalize(entity.absolute.path);
        if (_isAllowed(entityPath)) {
          yield entity;
        }
      }
    }
  }

  /// Loads a thumbnail for [item] on demand. Returns null when unavailable.
  Future<Uint8List?> thumbnailFor(
    RecoverableItem item, {
    int size = 256,
  }) async {
    if (item.thumbnail != null) return item.thumbnail;
    if (item.assetId != null) {
      final asset = await AssetEntity.fromId(item.assetId!);
      if (asset == null) return null;
      return asset.thumbnailDataWithSize(ThumbnailSize.square(size));
    }
    // File-backed items: only images can be cheaply previewed here; video
    // thumbnails are handled at a higher layer (video_thumbnail) to keep this
    // repository free of heavy decoding.
    if (item.filePath != null && item.type == MediaType.photo) {
      final file = File(item.filePath!);
      if (await file.exists()) {
        return file.readAsBytes();
      }
    }
    return null;
  }

  /// The list of app-accessible cache/temp roots to sweep (path_provider only).
  Future<List<Directory>> appAccessibleCacheDirs() async {
    await _ensureRootsInitialized();
    final dirs = <Directory>[];
    dirs.add(await getTemporaryDirectory());
    dirs.add(await getApplicationSupportDirectory());
    if (Platform.isAndroid) {
      final external = await getExternalCacheDirectories();
      if (external != null) dirs.addAll(external);
    }
    return dirs;
  }

  bool _isAllowed(String normalizedPath) {
    for (final root in _allowedRoots) {
      if (_isWithin(root, normalizedPath)) return true;
    }
    for (final root in _userGrantedRoots) {
      if (_isWithin(root, normalizedPath)) return true;
    }
    return false;
  }

  static bool _isWithin(String root, String candidate) {
    if (candidate == root) return true;
    return p.isWithin(root, candidate);
  }

  Future<void> _ensureRootsInitialized() async {
    if (_rootsInitialized) return;
    // App-owned locations granted by the OS to this app only.
    final roots = <Directory>[
      await getTemporaryDirectory(),
      await getApplicationSupportDirectory(),
      await getApplicationDocumentsDirectory(),
    ];
    if (Platform.isAndroid) {
      final extFiles = await getExternalStorageDirectory();
      if (extFiles != null) roots.add(extFiles);
      final extCache = await getExternalCacheDirectories();
      if (extCache != null) roots.addAll(extCache);
      final extStorage = await getExternalStorageDirectories();
      if (extStorage != null) roots.addAll(extStorage);
    }
    for (final dir in roots) {
      _allowedRoots.add(p.normalize(dir.absolute.path));
    }
    _rootsInitialized = true;
  }

  static RequestType _requestTypeFor(Set<MediaType> types) {
    final wantsPhoto = types.contains(MediaType.photo);
    final wantsVideo = types.contains(MediaType.video);
    if (wantsPhoto && wantsVideo) return RequestType.common;
    if (wantsPhoto) return RequestType.image;
    if (wantsVideo) return RequestType.video;
    return RequestType.common;
  }
}
