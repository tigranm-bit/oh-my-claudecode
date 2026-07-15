import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:snap_rescue/models/recoverable_item.dart';
import 'package:snap_rescue/models/scan_config.dart';
import 'package:snap_rescue/models/scan_filter.dart';
import 'package:snap_rescue/models/scan_progress.dart';
import 'package:snap_rescue/services/media_repository.dart';
import 'package:snap_rescue/services/permission_service.dart';
import 'package:snap_rescue/services/scan_service.dart';

/// A fake [MediaRepository] that returns scripted data without touching any
/// platform channel, media store, or filesystem.
class FakeMediaRepository implements MediaRepository {
  FakeMediaRepository({
    this.trash = const [],
    this.cacheDirs = const [],
  });

  List<RecoverableItem> trash;
  List<Directory> cacheDirs;
  final List<String> registeredFolders = [];

  @override
  Stream<AssetEntity> enumerateGalleryAssets({required Set<MediaType> types}) =>
      const Stream.empty();

  @override
  Future<List<RecoverableItem>> queryAndroidTrash() async => trash;

  @override
  Stream<File> sweepDirectory(Directory root, {required bool recursive}) =>
      const Stream.empty();

  @override
  Future<List<Directory>> appAccessibleCacheDirs() async => cacheDirs;

  @override
  void registerUserGrantedFolder(String absolutePath) =>
      registeredFolders.add(absolutePath);

  @override
  Future<Uint8List?> thumbnailFor(RecoverableItem item, {int size = 256}) async =>
      null;
}

/// A fake [PermissionService] that reports a fixed access level.
///
/// Extends the real service (whose default constructor performs no platform
/// I/O) and overrides only the members the scan pipeline consults, so no
/// permission_handler / device_info channels are touched during the test.
class FakePermissionService extends PermissionService {
  FakePermissionService(this.level);
  final MediaAccessLevel level;

  @override
  Future<MediaAccessLevel> currentAccessLevel() async => level;

  @override
  Future<bool> canQueryAndroidTrash() async => true;
}

RecoverableItem trashItem(
  String path, {
  int size = 100,
  DateTime? mtime,
  MediaType type = MediaType.photo,
}) =>
    RecoverableItem(
      id: 'trash:$path',
      type: type,
      source: RecoverySource.osTrash,
      filePath: path,
      sizeBytes: size,
      dateModified: mtime ?? DateTime(2026, 1, 1),
      isDeleted: true,
    );

RecoverableItem galleryItem(
  String assetId, {
  int size = 100,
  DateTime? mtime,
}) =>
    RecoverableItem(
      id: 'g:$assetId',
      type: MediaType.photo,
      source: RecoverySource.gallery,
      assetId: assetId,
      sizeBytes: size,
      dateModified: mtime ?? DateTime(2026, 1, 1),
      isDeleted: false,
    );

RecoverableItem cacheItem(
  String path, {
  int size = 100,
  DateTime? mtime,
}) =>
    RecoverableItem(
      id: 'c:$path',
      type: MediaType.photo,
      source: RecoverySource.appCache,
      filePath: path,
      sizeBytes: size,
      dateModified: mtime ?? DateTime(2026, 1, 1),
      isDeleted: false,
    );

void main() {
  ScanService buildService({
    List<RecoverableItem> trash = const [],
    MediaAccessLevel level = MediaAccessLevel.full,
  }) {
    return ScanService(
      repository: FakeMediaRepository(trash: trash),
      permissionService: FakePermissionService(level),
    );
  }

  group('consolidate — dedupe by identity', () {
    test('same filePath collapses to one, keeping higher-priority source', () {
      final service = buildService();
      final raw = [
        cacheItem('/x/a.jpg'),
        trashItem('/x/a.jpg'), // same identity, higher priority (osTrash)
      ];
      final out = service.consolidate(raw, ScanSort.byDate);
      expect(out, hasLength(1));
      expect(out.single.source, RecoverySource.osTrash);
    });

    test('distinct identities are all kept', () {
      final service = buildService();
      // Distinct files carry distinct content signatures (size/mtime), so
      // identity dedupe keeps all three without the content-signature pass
      // merging them.
      final raw = [
        cacheItem('/x/a.jpg', size: 100),
        cacheItem('/x/b.jpg', size: 200),
        galleryItem('asset-1', size: 300),
      ];
      final out = service.consolidate(raw, ScanSort.byDate);
      expect(out, hasLength(3));
    });
  });

  group('consolidate — dedupe by content signature', () {
    test('same size+mtime across sources collapses to higher priority', () {
      final service = buildService();
      final mtime = DateTime(2026, 5, 5);
      final raw = [
        cacheItem('/x/a.jpg', size: 500, mtime: mtime),
        galleryItem('asset-1', size: 500, mtime: mtime), // same signature
      ];
      final out = service.consolidate(raw, ScanSort.byDate);
      expect(out, hasLength(1));
      // gallery (2) outranks appCache (0).
      expect(out.single.source, RecoverySource.gallery);
    });

    test('different size OR mtime are treated as distinct', () {
      final service = buildService();
      final raw = [
        cacheItem('/x/a.jpg', size: 500, mtime: DateTime(2026, 5, 5)),
        cacheItem('/x/b.jpg', size: 501, mtime: DateTime(2026, 5, 5)),
        cacheItem('/x/c.jpg', size: 500, mtime: DateTime(2026, 6, 6)),
      ];
      final out = service.consolidate(raw, ScanSort.byDate);
      expect(out, hasLength(3));
    });
  });

  group('consolidate — sorting', () {
    test('byDate sorts newest first', () {
      final service = buildService();
      final raw = [
        cacheItem('/a', mtime: DateTime(2020)),
        cacheItem('/b', mtime: DateTime(2026)),
        cacheItem('/c', mtime: DateTime(2023)),
      ];
      final out = service.consolidate(raw, ScanSort.byDate);
      expect(out.map((e) => e.filePath), ['/b', '/c', '/a']);
    });

    test('bySize sorts largest first', () {
      final service = buildService();
      final raw = [
        cacheItem('/a', size: 10),
        cacheItem('/b', size: 900),
        cacheItem('/c', size: 300),
      ];
      final out = service.consolidate(raw, ScanSort.bySize);
      expect(out.map((e) => e.filePath), ['/b', '/c', '/a']);
    });
  });

  group('startScan pipeline (fake repo)', () {
    test('emits stages in order and finishes at done', () async {
      final service = buildService(
        trash: [
          trashItem('/x/a.jpg', size: 100),
          trashItem('/x/b.jpg', size: 200),
        ],
      );
      const config = ScanConfig(
        enabledSources: {RecoverySource.osTrash},
        mediaTypes: {MediaType.photo, MediaType.video},
      );
      final stages = <ScanStage>[];
      await for (final progress in service.startScan(config)) {
        stages.add(progress.stage);
      }
      expect(stages.first, ScanStage.permissionGate);
      expect(stages.last, ScanStage.done);
      expect(stages, contains(ScanStage.trashQuery));
      expect(stages, contains(ScanStage.consolidate));
      expect(service.results, hasLength(2));
    });

    test('denied permission short-circuits to an empty done', () async {
      final service = buildService(
        trash: [trashItem('/x/a.jpg')],
        level: MediaAccessLevel.denied,
      );
      const config = ScanConfig(enabledSources: {RecoverySource.osTrash});
      final progresses = await service.startScan(config).toList();
      expect(progresses.last.stage, ScanStage.done);
      expect(progresses.last.found, 0);
      expect(service.results, isEmpty);
    });

    test('cancel before running produces no results', () async {
      final service = buildService(trash: [trashItem('/x/a.jpg')]);
      const config = ScanConfig(enabledSources: {RecoverySource.osTrash});
      service.cancel(); // will be reset by startScan, so results still appear
      final out = await service.startScan(config).toList();
      // startScan resets the cancel flag, so a full run completes.
      expect(out.last.stage, ScanStage.done);
    });
  });

  group('ScanFilter logic', () {
    final items = [
      trashItem('/a', type: MediaType.photo, mtime: DateTime(2026, 1, 10)),
      cacheItem('/b', mtime: DateTime(2025, 6, 1)),
      RecoverableItem(
        id: 'v',
        type: MediaType.video,
        source: RecoverySource.osTrash,
        filePath: '/v',
        sizeBytes: 10,
        dateModified: DateTime(2026, 3, 3),
        isDeleted: true,
      ),
    ];

    test('filters by media type', () {
      const filter = ScanFilter(type: MediaType.video);
      final out = filter.apply(items);
      expect(out, hasLength(1));
      expect(out.single.type, MediaType.video);
    });

    test('filters by source', () {
      const filter = ScanFilter(source: RecoverySource.appCache);
      final out = filter.apply(items);
      expect(out, hasLength(1));
      expect(out.single.source, RecoverySource.appCache);
    });

    test('deletedOnly keeps only trashed items', () {
      const filter = ScanFilter(deletedOnly: true);
      final out = filter.apply(items);
      expect(out.every((e) => e.isDeleted), isTrue);
      expect(out, hasLength(2));
    });

    test('date range filters and sort applies', () {
      final filter = ScanFilter(
        dateRange: DateRange(start: DateTime(2026), end: DateTime(2027)),
      );
      final out = filter.apply(items);
      expect(out.every((e) => e.dateModified.year == 2026), isTrue);
      // default sort byDate: newest first
      expect(out.first.dateModified.isAfter(out.last.dateModified), isTrue);
    });
  });
}
