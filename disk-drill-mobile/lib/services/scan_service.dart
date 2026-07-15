import 'dart:async';
import 'dart:io';

import 'package:mime/mime.dart';
import 'package:photo_manager/photo_manager.dart';

import '../models/recoverable_item.dart';
import '../models/scan_config.dart';
import '../models/scan_filter.dart';
import '../models/scan_progress.dart';
import 'media_repository.dart';
import 'permission_service.dart';

/// Orchestrates the discrete scan pipeline described by the SnapRescue plan.
///
/// The pipeline streams [ScanProgress] as it advances through the stages of
/// [ScanStage], and is cancellable mid-stage via [cancel]. It performs no raw
/// undelete or carving — it consolidates media reachable through the OS media
/// store, the OS trash, app-accessible caches, and user-granted folders.
class ScanService {
  ScanService({
    required MediaRepository repository,
    required PermissionService permissionService,
  })  : _repo = repository,
        _permissions = permissionService;

  final MediaRepository _repo;
  final PermissionService _permissions;

  final List<RecoverableItem> _results = <RecoverableItem>[];
  bool _cancelled = false;
  int _idCounter = 0;

  /// The consolidated results from the most recent scan.
  List<RecoverableItem> get results => List.unmodifiable(_results);

  /// Requests cancellation. The active stage stops at its next checkpoint.
  void cancel() => _cancelled = true;

  /// Runs the full pipeline, yielding progress. Safe to re-run.
  Stream<ScanProgress> startScan(ScanConfig config) async* {
    _cancelled = false;
    _results.clear();
    _idCounter = 0;

    var found = 0;
    var scanned = 0;

    // ---- Stage: PermissionGate -------------------------------------------
    yield ScanProgress(
      stage: ScanStage.permissionGate,
      found: found,
      scanned: scanned,
    );
    final level = await _permissions.currentAccessLevel();
    if (level == MediaAccessLevel.denied) {
      // Nothing accessible; emit an honest, empty completion.
      yield const ScanProgress(
        stage: ScanStage.done,
        found: 0,
        scanned: 0,
        currentPath: 'Media access denied',
      );
      return;
    }
    if (_cancelled) return;

    final raw = <RecoverableItem>[];

    // ---- Stage: GalleryIndex ---------------------------------------------
    if (config.isSourceEnabled(RecoverySource.gallery)) {
      yield ScanProgress(
        stage: ScanStage.galleryIndex,
        found: found,
        scanned: scanned,
      );
      await for (final asset
          in _repo.enumerateGalleryAssets(types: config.mediaTypes)) {
        if (_cancelled) return;
        scanned++;
        final item = await _itemFromAsset(asset);
        if (item != null) {
          raw.add(item);
          found++;
        }
        if (scanned % 50 == 0) {
          yield ScanProgress(
            stage: ScanStage.galleryIndex,
            found: found,
            scanned: scanned,
            currentPath: asset.id,
          );
        }
      }
    }
    if (_cancelled) return;

    // ---- Stage: TrashQuery -----------------------------------------------
    if (config.isSourceEnabled(RecoverySource.osTrash)) {
      yield ScanProgress(
        stage: ScanStage.trashQuery,
        found: found,
        scanned: scanned,
        currentPath: Platform.isIOS
            ? 'iOS has no app-accessible trash — check Photos > Recently Deleted'
            : null,
      );
      final trashed = await _repo.queryAndroidTrash();
      for (final item in trashed) {
        if (_cancelled) return;
        raw.add(item);
        found++;
        scanned++;
      }
    }
    if (_cancelled) return;

    // ---- Stage: CacheSweep -----------------------------------------------
    if (config.isSourceEnabled(RecoverySource.appCache)) {
      final cacheDirs = await _repo.appAccessibleCacheDirs();
      for (final dir in cacheDirs) {
        if (_cancelled) return;
        yield ScanProgress(
          stage: ScanStage.cacheSweep,
          found: found,
          scanned: scanned,
          currentPath: dir.path,
        );
        await for (final file in _repo.sweepDirectory(dir, recursive: true)) {
          if (_cancelled) return;
          scanned++;
          final item = await _itemFromFile(file, RecoverySource.appCache);
          if (item != null) {
            raw.add(item);
            found++;
          }
        }
      }
    }
    if (_cancelled) return;

    // ---- Stage: UserFolderSweep ------------------------------------------
    if (config.isSourceEnabled(RecoverySource.userFolder)) {
      for (final folder in config.userFolders) {
        if (_cancelled) return;
        _repo.registerUserGrantedFolder(folder);
        yield ScanProgress(
          stage: ScanStage.userFolderSweep,
          found: found,
          scanned: scanned,
          currentPath: folder,
        );
        final dir = Directory(folder);
        await for (final file in _repo.sweepDirectory(dir, recursive: true)) {
          if (_cancelled) return;
          scanned++;
          final item = await _itemFromFile(file, RecoverySource.userFolder);
          if (item != null) {
            raw.add(item);
            found++;
          }
        }
      }
    }
    if (_cancelled) return;

    // ---- Stage: Consolidate ----------------------------------------------
    yield ScanProgress(
      stage: ScanStage.consolidate,
      found: found,
      scanned: scanned,
    );
    final consolidated = consolidate(raw, ScanSort.byDate);
    _results
      ..clear()
      ..addAll(consolidated);
    if (_cancelled) return;

    // ---- Stage: Thumbnails (non-blocking placeholder) --------------------
    // Thumbnails are loaded lazily on demand by the UI via
    // MediaRepository.thumbnailFor; this stage only signals readiness.
    yield ScanProgress(
      stage: ScanStage.thumbnails,
      found: _results.length,
      scanned: scanned,
    );
    if (_cancelled) return;

    // ---- Stage: Done -----------------------------------------------------
    yield ScanProgress(
      stage: ScanStage.done,
      found: _results.length,
      scanned: scanned,
    );
  }

  /// Consolidates a raw item list: dedupe by identity (assetId/filePath), then
  /// by content signature (size + modification time), then sorts.
  ///
  /// When two items share a content signature, the one from the
  /// higher-priority source is kept (osTrash > gallery > userFolder > appCache)
  /// because trash restore and gallery are the most useful recovery lanes.
  ///
  /// Pure and side-effect free — the primary unit under test.
  List<RecoverableItem> consolidate(
    List<RecoverableItem> raw,
    ScanSort sort,
  ) {
    // Pass 1: dedupe by identity key.
    final byIdentity = <String, RecoverableItem>{};
    for (final item in raw) {
      final key = 'id:${item.assetId ?? item.filePath}';
      final existing = byIdentity[key];
      if (existing == null ||
          _sourcePriority(item.source) > _sourcePriority(existing.source)) {
        byIdentity[key] = item;
      }
    }

    // Pass 2: dedupe by content signature (size + mtime). Only items with a
    // known byte size participate — size-0 items (e.g. gallery assets whose
    // exact size isn't available synchronously) are passed through untouched
    // so two distinct photos sharing an mtime millisecond can't collapse.
    final bySignature = <String, RecoverableItem>{};
    final passthrough = <RecoverableItem>[];
    for (final item in byIdentity.values) {
      if (item.sizeBytes <= 0) {
        passthrough.add(item);
        continue;
      }
      final key =
          'sig:${item.sizeBytes}:${item.dateModified.millisecondsSinceEpoch}';
      final existing = bySignature[key];
      if (existing == null ||
          _sourcePriority(item.source) > _sourcePriority(existing.source)) {
        bySignature[key] = item;
      }
    }

    final deduped = [...bySignature.values, ...passthrough];
    switch (sort) {
      case ScanSort.byDate:
        deduped.sort((a, b) => b.dateModified.compareTo(a.dateModified));
        break;
      case ScanSort.bySize:
        deduped.sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
        break;
    }
    return deduped;
  }

  static int _sourcePriority(RecoverySource source) {
    switch (source) {
      case RecoverySource.osTrash:
        return 3;
      case RecoverySource.gallery:
        return 2;
      case RecoverySource.userFolder:
        return 1;
      case RecoverySource.appCache:
        return 0;
    }
  }

  Future<RecoverableItem?> _itemFromAsset(AssetEntity asset) async {
    if (asset.type != AssetType.image && asset.type != AssetType.video) {
      return null; // Skip audio/other.
    }
    final resolvedType =
        asset.type == AssetType.video ? MediaType.video : MediaType.photo;
    // AssetEntity does not expose an exact byte size synchronously; leave it 0
    // rather than reporting a misleading value (e.g. pixel count).
    return RecoverableItem(
      id: 'g${_idCounter++}',
      type: resolvedType,
      source: RecoverySource.gallery,
      assetId: asset.id,
      sizeBytes: 0,
      dateModified: asset.modifiedDateTime,
      isDeleted: false,
    );
  }

  Future<RecoverableItem?> _itemFromFile(
    File file,
    RecoverySource source,
  ) async {
    final mimeType = lookupMimeType(file.path) ?? '';
    final MediaType type;
    if (mimeType.startsWith('image/')) {
      type = MediaType.photo;
    } else if (mimeType.startsWith('video/')) {
      type = MediaType.video;
    } else {
      return null; // Not media — ignore.
    }
    FileStat stat;
    try {
      stat = await file.stat();
    } on FileSystemException {
      return null;
    }
    return RecoverableItem(
      id: 'f${_idCounter++}',
      type: type,
      source: source,
      filePath: file.path,
      sizeBytes: stat.size,
      dateModified: stat.modified,
      isDeleted: false,
    );
  }
}
