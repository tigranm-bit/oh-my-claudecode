import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snap_rescue/models/recoverable_item.dart';
import 'package:snap_rescue/models/scan_filter.dart';
import 'package:snap_rescue/services/providers.dart';

import '../util/formatters.dart';
import '../util/source_presentation.dart';

/// Horizontally scrolling filter controls bound to [filterProvider].
///
/// Uses [ScanFilter.copyWith] (with its `clearX` flags) so a chip can reset a
/// field back to "any".
class FilterBar extends ConsumerWidget {
  const FilterBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(filterProvider);

    void set(ScanFilter next) =>
        ref.read(filterProvider.notifier).state = next;

    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          // Media type
          _chip(
            context,
            label: 'All media',
            selected: filter.type == null,
            onTap: () => set(filter.copyWith(clearType: true)),
          ),
          _chip(
            context,
            label: 'Photos',
            icon: Icons.image_outlined,
            selected: filter.type == MediaType.photo,
            onTap: () => set(filter.copyWith(type: MediaType.photo)),
          ),
          _chip(
            context,
            label: 'Videos',
            icon: Icons.videocam_outlined,
            selected: filter.type == MediaType.video,
            onTap: () => set(filter.copyWith(type: MediaType.video)),
          ),
          _divider(context),
          // Source
          _chip(
            context,
            label: 'Any source',
            selected: filter.source == null,
            onTap: () => set(filter.copyWith(clearSource: true)),
          ),
          for (final src in RecoverySource.values)
            _chip(
              context,
              label: sourceInfo(src).shortLabel,
              icon: sourceInfo(src).icon,
              selected: filter.source == src,
              onTap: () => set(filter.copyWith(source: src)),
            ),
          _divider(context),
          // Deleted only
          _chip(
            context,
            label: 'Trashed only',
            icon: Icons.delete_outline,
            selected: filter.deletedOnly,
            onTap: () =>
                set(filter.copyWith(deletedOnly: !filter.deletedOnly)),
          ),
          _divider(context),
          // Date range
          _chip(
            context,
            label: _dateLabel(filter.dateRange),
            icon: Icons.date_range_outlined,
            selected: filter.dateRange != null,
            onTap: () async {
              final now = DateTime.now();
              final picked = await showDateRangePicker(
                context: context,
                firstDate: DateTime(now.year - 20),
                lastDate: now,
              );
              if (picked != null) {
                // showDateRangePicker end is inclusive; DateRange.end is
                // exclusive, so push it to the next day to include the last day.
                set(filter.copyWith(
                  dateRange: DateRange(
                    start: picked.start,
                    end: picked.end.add(const Duration(days: 1)),
                  ),
                ),);
              }
            },
            onClear: filter.dateRange == null
                ? null
                : () => set(filter.copyWith(clearDateRange: true)),
          ),
          _divider(context),
          // Sort
          _chip(
            context,
            label: 'Newest',
            icon: Icons.schedule,
            selected: filter.sort == ScanSort.byDate,
            onTap: () => set(filter.copyWith(sort: ScanSort.byDate)),
          ),
          _chip(
            context,
            label: 'Largest',
            icon: Icons.data_usage,
            selected: filter.sort == ScanSort.bySize,
            onTap: () => set(filter.copyWith(sort: ScanSort.bySize)),
          ),
        ],
      ),
    );
  }

  String _dateLabel(DateRange? range) {
    if (range == null) return 'Any date';
    final start = range.start;
    // DateRange.end is exclusive; show the inclusive last day.
    final endInclusive = range.end?.subtract(const Duration(days: 1));
    if (start != null && endInclusive != null) {
      return '${formatDate(start)} – ${formatDate(endInclusive)}';
    }
    if (start != null) return 'From ${formatDate(start)}';
    if (endInclusive != null) return 'Until ${formatDate(endInclusive)}';
    return 'Any date';
  }

  Widget _chip(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
    IconData? icon,
    VoidCallback? onClear,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Center(
        child: FilterChip(
          label: Text(label),
          avatar: icon == null ? null : Icon(icon, size: 18),
          selected: selected,
          onSelected: (_) => onTap(),
          onDeleted: onClear,
          deleteIcon: onClear == null ? null : const Icon(Icons.close, size: 16),
        ),
      ),
    );
  }

  Widget _divider(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        child: VerticalDivider(
          width: 1,
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
      );
}
