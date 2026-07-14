import 'dart:typed_data';

/// The kind of media a [RecoverableItem] represents.
enum MediaType { photo, video }

/// Where a [RecoverableItem] was discovered during a scan.
///
/// - [gallery]: an asset indexed by the OS media store (via photo_manager).
/// - [osTrash]: an item currently in the OS-managed trash/recently-deleted
///   bucket (Android 11+ MediaStore trash). Restorable with OS consent.
/// - [appCache]: a file found in an app-accessible cache/temporary directory.
/// - [userFolder]: a file found inside a folder the user explicitly granted
///   access to (SAF / file_picker).
enum RecoverySource { gallery, osTrash, appCache, userFolder }

/// An immutable description of a single media item that may be recoverable.
///
/// Exactly one of [assetId] or [filePath] must be non-null:
/// - [assetId] identifies an OS media-store asset (photo_manager `AssetEntity`).
/// - [filePath] identifies a plain file on accessible storage.
///
/// This class performs NO raw-disk carving or undelete. It only models media
/// that is reachable through the OS media store, the OS trash, app-accessible
/// caches, or user-granted folders.
class RecoverableItem {
  RecoverableItem({
    required this.id,
    required this.type,
    required this.source,
    this.assetId,
    this.filePath,
    required this.sizeBytes,
    required this.dateModified,
    required this.isDeleted,
    this.thumbnail,
  }) : assert(
          (assetId == null) != (filePath == null),
          'Exactly one of assetId or filePath must be non-null.',
        );

  /// Stable, unique identifier for this item within a scan session.
  final String id;

  /// Whether this item is a photo or a video.
  final MediaType type;

  /// Where the item was discovered.
  final RecoverySource source;

  /// OS media-store asset id, if this item is backed by an `AssetEntity`.
  final String? assetId;

  /// Absolute file path, if this item is backed by a plain file.
  final String? filePath;

  /// Size of the underlying media in bytes.
  final int sizeBytes;

  /// Last modification time of the underlying media.
  final DateTime dateModified;

  /// Whether the OS currently reports this item as trashed/deleted.
  final bool isDeleted;

  /// Optional decoded thumbnail bytes. Loaded lazily/on-demand — never
  /// required for a valid item.
  final Uint8List? thumbnail;

  RecoverableItem copyWith({
    String? id,
    MediaType? type,
    RecoverySource? source,
    String? assetId,
    String? filePath,
    int? sizeBytes,
    DateTime? dateModified,
    bool? isDeleted,
    Uint8List? thumbnail,
  }) {
    return RecoverableItem(
      id: id ?? this.id,
      type: type ?? this.type,
      source: source ?? this.source,
      assetId: assetId ?? this.assetId,
      filePath: filePath ?? this.filePath,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      dateModified: dateModified ?? this.dateModified,
      isDeleted: isDeleted ?? this.isDeleted,
      thumbnail: thumbnail ?? this.thumbnail,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RecoverableItem &&
        other.id == id &&
        other.type == type &&
        other.source == source &&
        other.assetId == assetId &&
        other.filePath == filePath &&
        other.sizeBytes == sizeBytes &&
        other.dateModified == dateModified &&
        other.isDeleted == isDeleted;
  }

  @override
  int get hashCode => Object.hash(
        id,
        type,
        source,
        assetId,
        filePath,
        sizeBytes,
        dateModified,
        isDeleted,
      );

  @override
  String toString() =>
      'RecoverableItem(id: $id, type: $type, source: $source, '
      'assetId: $assetId, filePath: $filePath, sizeBytes: $sizeBytes, '
      'isDeleted: $isDeleted)';
}
