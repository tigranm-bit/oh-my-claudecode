/// Discrete stages of the scan pipeline, emitted in order.
///
/// The pipeline streams a [ScanProgress] as it moves through these stages so
/// the UI can render honest, granular progress. Each stage is cancellable
/// mid-flight.
enum ScanStage {
  /// Verifying/requesting media permissions before any indexing.
  permissionGate,

  /// Indexing OS media-store assets (photo_manager).
  galleryIndex,

  /// Querying the OS trash bucket (Android 11+ only; empty elsewhere).
  trashQuery,

  /// Sweeping app-accessible cache/temporary directories.
  cacheSweep,

  /// Sweeping user-granted folders (SAF / file_picker).
  userFolderSweep,

  /// Deduplicating and sorting the consolidated result set.
  consolidate,

  /// Lazily preparing thumbnails (non-blocking).
  thumbnails,

  /// Scan complete.
  done,
}

/// An immutable snapshot of scan progress emitted by the scan pipeline.
class ScanProgress {
  const ScanProgress({
    required this.stage,
    required this.found,
    required this.scanned,
    this.currentPath,
  });

  /// The stage currently executing.
  final ScanStage stage;

  /// Count of recoverable items found so far.
  final int found;

  /// Count of assets/files scanned so far (denominator-ish for progress).
  final int scanned;

  /// The path or asset currently being processed, if meaningful.
  final String? currentPath;

  ScanProgress copyWith({
    ScanStage? stage,
    int? found,
    int? scanned,
    String? currentPath,
  }) {
    return ScanProgress(
      stage: stage ?? this.stage,
      found: found ?? this.found,
      scanned: scanned ?? this.scanned,
      currentPath: currentPath ?? this.currentPath,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ScanProgress &&
        other.stage == stage &&
        other.found == found &&
        other.scanned == scanned &&
        other.currentPath == currentPath;
  }

  @override
  int get hashCode => Object.hash(stage, found, scanned, currentPath);

  @override
  String toString() =>
      'ScanProgress(stage: $stage, found: $found, scanned: $scanned, '
      'currentPath: $currentPath)';
}
