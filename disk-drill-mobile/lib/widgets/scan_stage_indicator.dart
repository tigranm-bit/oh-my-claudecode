import 'package:flutter/material.dart';
import 'package:snap_rescue/models/scan_progress.dart';

/// A vertical stepper visualizing the stages of a scan. Stages before the
/// current one are marked complete, the current one animates, and later stages
/// are pending. Driven by a [ScanProgress] snapshot.
class ScanStageIndicator extends StatelessWidget {
  const ScanStageIndicator({super.key, required this.progress});

  final ScanProgress progress;

  static const List<ScanStage> _order = [
    ScanStage.permissionGate,
    ScanStage.galleryIndex,
    ScanStage.trashQuery,
    ScanStage.cacheSweep,
    ScanStage.userFolderSweep,
    ScanStage.consolidate,
    ScanStage.thumbnails,
    ScanStage.done,
  ];

  static String label(ScanStage stage) {
    switch (stage) {
      case ScanStage.permissionGate:
        return 'Checking access';
      case ScanStage.galleryIndex:
        return 'Indexing photo gallery';
      case ScanStage.trashQuery:
        return 'Querying OS trash';
      case ScanStage.cacheSweep:
        return 'Sweeping app caches';
      case ScanStage.userFolderSweep:
        return 'Scanning your folders';
      case ScanStage.consolidate:
        return 'Consolidating results';
      case ScanStage.thumbnails:
        return 'Building thumbnails';
      case ScanStage.done:
        return 'Finished';
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = _order.indexOf(progress.stage);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < _order.length; i++)
          _StageRow(
            label: label(_order[i]),
            state: i < currentIndex
                ? _StepState.done
                : i == currentIndex
                    ? (_order[i] == ScanStage.done
                        ? _StepState.done
                        : _StepState.active)
                    : _StepState.pending,
            isLast: i == _order.length - 1,
          ),
      ],
    );
  }
}

enum _StepState { done, active, pending }

class _StageRow extends StatelessWidget {
  const _StageRow({
    required this.label,
    required this.state,
    required this.isLast,
  });

  final String label;
  final _StepState state;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final Color color;
    final Widget marker;
    switch (state) {
      case _StepState.done:
        color = scheme.primary;
        marker = Icon(Icons.check_circle, color: color, size: 24);
        break;
      case _StepState.active:
        color = scheme.primary;
        marker = SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2.5, color: color),
        );
        break;
      case _StepState.pending:
        color = scheme.outlineVariant;
        marker = Icon(Icons.radio_button_unchecked, color: color, size: 24);
        break;
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              marker,
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: state == _StepState.done
                        ? scheme.primary
                        : scheme.outlineVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 18),
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    fontWeight: state == _StepState.active
                        ? FontWeight.w600
                        : FontWeight.w400,
                    color: state == _StepState.pending
                        ? scheme.onSurfaceVariant
                        : scheme.onSurface,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
