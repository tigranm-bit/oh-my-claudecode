import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snap_rescue/models/scan_progress.dart';
import 'package:snap_rescue/services/providers.dart';

import '../app_router.dart';
import '../util/formatters.dart';
import '../widgets/scan_stage_indicator.dart';

/// Live scan screen. Watches `scanProgressProvider` (a nullable snapshot pushed
/// by the scan controller) and shows the stage stepper, running counts, and the
/// path currently being scanned. When the snapshot reaches [ScanStage.done] it
/// navigates on to the results.
class ScanProgressScreen extends ConsumerWidget {
  const ScanProgressScreen({super.key});

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    await ref.read(scanControllerProvider).cancel();
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Auto-advance to results when the scan finishes.
    ref.listen<ScanProgress?>(scanProgressProvider, (prev, next) {
      if (next != null && next.stage == ScanStage.done) {
        Navigator.of(context).pushReplacementNamed(AppRoutes.results);
      }
    });

    final progress = ref.watch(scanProgressProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Scanning'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: progress == null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 16),
                    Text('Starting scan…', style: theme.textTheme.bodyMedium),
                  ],
                ),
              )
            : _ScanBody(progress: progress),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: OutlinedButton.icon(
            onPressed: () => _cancel(context, ref),
            icon: const Icon(Icons.stop_circle_outlined),
            label: const Text('Cancel scan'),
          ),
        ),
      ),
    );
  }
}

class _ScanBody extends StatelessWidget {
  const _ScanBody({required this.progress});

  final ScanProgress progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            Expanded(
              child: _Counter(
                value: progress.found.toString(),
                label: 'Items found',
                emphasize: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _Counter(
                value: progress.scanned.toString(),
                label: 'Locations scanned',
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (progress.currentPath != null && progress.currentPath!.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(Icons.travel_explore, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    truncatePath(progress.currentPath!, max: 52),
                    style: theme.textTheme.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 24),
        Text('Progress', style: theme.textTheme.titleMedium),
        const SizedBox(height: 12),
        ScanStageIndicator(progress: progress),
      ],
    );
  }
}

class _Counter extends StatelessWidget {
  const _Counter({
    required this.value,
    required this.label,
    this.emphasize = false,
  });

  final String value;
  final String label;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: emphasize ? scheme.primaryContainer : scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: emphasize ? scheme.onPrimaryContainer : scheme.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color:
                  emphasize ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
