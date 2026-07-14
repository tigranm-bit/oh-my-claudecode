import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:snap_rescue/models/recoverable_item.dart';

void main() {
  RecoverableItem fileItem() => RecoverableItem(
        id: 'a',
        type: MediaType.photo,
        source: RecoverySource.appCache,
        filePath: '/cache/a.jpg',
        sizeBytes: 100,
        dateModified: DateTime(2026, 1, 1),
        isDeleted: false,
      );

  group('RecoverableItem invariants', () {
    test('accepts exactly assetId only', () {
      final item = RecoverableItem(
        id: 'g1',
        type: MediaType.photo,
        source: RecoverySource.gallery,
        assetId: 'asset-1',
        sizeBytes: 10,
        dateModified: DateTime(2026),
        isDeleted: false,
      );
      expect(item.assetId, 'asset-1');
      expect(item.filePath, isNull);
    });

    test('accepts exactly filePath only', () {
      expect(fileItem().filePath, '/cache/a.jpg');
      expect(fileItem().assetId, isNull);
    });

    test('throws when BOTH assetId and filePath are provided', () {
      expect(
        () => RecoverableItem(
          id: 'x',
          type: MediaType.photo,
          source: RecoverySource.gallery,
          assetId: 'asset-1',
          filePath: '/cache/a.jpg',
          sizeBytes: 10,
          dateModified: DateTime(2026),
          isDeleted: false,
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('throws when NEITHER assetId nor filePath is provided', () {
      expect(
        () => RecoverableItem(
          id: 'x',
          type: MediaType.photo,
          source: RecoverySource.gallery,
          sizeBytes: 10,
          dateModified: DateTime(2026),
          isDeleted: false,
        ),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('copyWith / equality', () {
    test('copyWith updates only the requested field', () {
      final updated = fileItem().copyWith(sizeBytes: 999, isDeleted: true);
      expect(updated.sizeBytes, 999);
      expect(updated.isDeleted, isTrue);
      expect(updated.filePath, '/cache/a.jpg');
      expect(updated.id, 'a');
    });

    test('copyWith can attach a thumbnail', () {
      final bytes = Uint8List.fromList([1, 2, 3]);
      final withThumb = fileItem().copyWith(thumbnail: bytes);
      expect(withThumb.thumbnail, bytes);
    });

    test('equality ignores thumbnail bytes', () {
      final a = fileItem();
      final b = fileItem().copyWith(thumbnail: Uint8List.fromList([9]));
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
    });

    test('items with different ids are not equal', () {
      final a = fileItem();
      final b = fileItem().copyWith(id: 'b');
      expect(a, isNot(equals(b)));
    });
  });
}
