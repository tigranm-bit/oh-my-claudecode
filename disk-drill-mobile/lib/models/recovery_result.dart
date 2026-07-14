import 'recoverable_item.dart';

/// Where a recovery operation writes its output.
///
/// - [trashRestore]: ask the OS to untrash an item (Android
///   createTrashRequest, user consent). Not available on iOS.
/// - [gallery]: save a copy back into the OS media store (photo_manager).
/// - [folder]: export copies into a user-granted folder.
/// - [share]: hand items to the OS share sheet (share_plus).
enum RecoveryDestination { trashRestore, gallery, folder, share }

/// The outcome of recovering a single [RecoverableItem].
class RecoveryResult {
  const RecoveryResult({
    required this.item,
    required this.success,
    this.message,
    this.outputPath,
  });

  /// A successful result with an optional resulting path.
  factory RecoveryResult.ok(
    RecoverableItem item, {
    String? outputPath,
    String? message,
  }) =>
      RecoveryResult(
        item: item,
        success: true,
        message: message,
        outputPath: outputPath,
      );

  /// A typed failure carrying honest, actionable guidance.
  factory RecoveryResult.failure(RecoverableItem item, String message) =>
      RecoveryResult(item: item, success: false, message: message);

  final RecoverableItem item;
  final bool success;

  /// Human-readable explanation or guidance (especially for failures).
  final String? message;

  /// Path/URI of the recovered output, when applicable.
  final String? outputPath;

  @override
  String toString() =>
      'RecoveryResult(success: $success, item: ${item.id}, message: $message)';
}

/// Aggregate result of recovering a batch of items.
class BatchResult {
  const BatchResult({required this.results, required this.destination});

  final List<RecoveryResult> results;
  final RecoveryDestination destination;

  int get total => results.length;
  int get succeeded => results.where((r) => r.success).length;
  int get failed => results.where((r) => !r.success).length;

  List<RecoveryResult> get failures =>
      results.where((r) => !r.success).toList(growable: false);

  @override
  String toString() =>
      'BatchResult(dest: $destination, $succeeded/$total succeeded)';
}
