import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/recoverable_item.dart';
import '../models/scan_config.dart';
import '../models/scan_filter.dart';
import '../models/scan_progress.dart';
import 'media_repository.dart';
import 'permission_service.dart';
import 'recovery_service.dart';
import 'scan_service.dart';

// ---------------------------------------------------------------------------
// Service instances (single source of truth for the UI layer).
// ---------------------------------------------------------------------------

final mediaRepositoryProvider = Provider<MediaRepository>((ref) {
  return MediaRepository();
});

final permissionServiceProvider = Provider<PermissionService>((ref) {
  return PermissionService();
});

final scanServiceProvider = Provider<ScanService>((ref) {
  return ScanService(
    repository: ref.watch(mediaRepositoryProvider),
    permissionService: ref.watch(permissionServiceProvider),
  );
});

final recoveryServiceProvider = Provider<RecoveryService>((ref) {
  return RecoveryService();
});

// ---------------------------------------------------------------------------
// UI-facing state providers (names fixed by the plan).
// ---------------------------------------------------------------------------

/// The configuration the next/last scan runs with.
final scanConfigProvider = StateProvider<ScanConfig>((ref) {
  return const ScanConfig();
});

/// The latest progress event from a running scan (null before any scan).
final scanProgressProvider = StateProvider<ScanProgress?>((ref) {
  return null;
});

/// The consolidated results of the most recent completed scan.
final resultsProvider = StateProvider<List<RecoverableItem>>((ref) {
  return const <RecoverableItem>[];
});

/// The active filter applied to [resultsProvider].
final filterProvider = StateProvider<ScanFilter>((ref) {
  return const ScanFilter();
});

/// The set of selected item ids (for batch recovery).
final selectionProvider = StateProvider<Set<String>>((ref) {
  return <String>{};
});

/// Results with the active filter + sort applied. Recomputes when either
/// [resultsProvider] or [filterProvider] changes.
final filteredResultsProvider = Provider<List<RecoverableItem>>((ref) {
  final results = ref.watch(resultsProvider);
  final filter = ref.watch(filterProvider);
  return filter.apply(results);
});

// ---------------------------------------------------------------------------
// Scan controller — drives the pipeline and feeds the state providers.
// ---------------------------------------------------------------------------

/// Coordinates running a scan: subscribes to [ScanService.startScan] and pushes
/// progress + results into the providers the UI watches.
class ScanController {
  ScanController(this._ref);

  final Ref _ref;
  StreamSubscription<ScanProgress>? _sub;

  bool get isScanning => _sub != null;

  /// Starts a scan using the current [scanConfigProvider]. Idempotent: a second
  /// call while running cancels the prior run first.
  Future<void> run() async {
    await cancel();
    final service = _ref.read(scanServiceProvider);
    final config = _ref.read(scanConfigProvider);
    _ref.read(selectionProvider.notifier).state = <String>{};

    final completer = Completer<void>();
    _sub = service.startScan(config).listen(
      (progress) {
        _ref.read(scanProgressProvider.notifier).state = progress;
        if (progress.stage == ScanStage.done) {
          _ref.read(resultsProvider.notifier).state = service.results;
        }
      },
      onError: (Object error, StackTrace stack) {
        if (!completer.isCompleted) completer.completeError(error, stack);
      },
      onDone: () {
        _ref.read(resultsProvider.notifier).state = service.results;
        _sub = null;
        if (!completer.isCompleted) completer.complete();
      },
      cancelOnError: true,
    );
    return completer.future;
  }

  /// Cancels an in-flight scan.
  Future<void> cancel() async {
    _ref.read(scanServiceProvider).cancel();
    await _sub?.cancel();
    _sub = null;
  }
}

final scanControllerProvider = Provider<ScanController>((ref) {
  final controller = ScanController(ref);
  ref.onDispose(() => controller.cancel());
  return controller;
});
