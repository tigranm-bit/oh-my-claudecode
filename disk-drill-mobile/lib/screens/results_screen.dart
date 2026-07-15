import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snap_rescue/services/providers.dart';

import '../app_router.dart';
import '../widgets/capability_notice.dart';
import '../widgets/filter_bar.dart';
import '../widgets/media_grid_tile.dart';

/// Results screen: a filterable grid of recoverable items with multi-select
/// and a "Recover (n)" action. A slim capability notice stays pinned so the
/// honesty disclosure is always visible.
class ResultsScreen extends ConsumerWidget {
  const ResultsScreen({super.key});

  void _toggleSelect(WidgetRef ref, String id) {
    final current = ref.read(selectionProvider);
    final next = {...current};
    if (!next.remove(id)) next.add(id);
    ref.read(selectionProvider.notifier).state = next;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(filteredResultsProvider);
    final selection = ref.watch(selectionProvider);
    final selectionMode = selection.isNotEmpty;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(selectionMode ? '${selection.length} selected' : 'Results'),
        leading: selectionMode
            ? IconButton(
                icon: const Icon(Icons.close),
                onPressed: () =>
                    ref.read(selectionProvider.notifier).state = {},
              )
            : null,
        actions: [
          if (items.isNotEmpty)
            TextButton(
              onPressed: () {
                final allIds = items.map((e) => e.id).toSet();
                final allSelected = selection.length == allIds.length &&
                    selection.containsAll(allIds);
                ref.read(selectionProvider.notifier).state =
                    allSelected ? {} : allIds;
              },
              child: Text(
                selection.length == items.length ? 'Clear' : 'Select all',
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          const CapabilityNotice(compact: true),
          const SizedBox(height: 8),
          const FilterBar(),
          const Divider(height: 1),
          Expanded(
            child: items.isEmpty
                ? _EmptyState(theme: theme)
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 140,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 1,
                    ),
                    itemCount: items.length,
                    itemBuilder: (context, i) {
                      final item = items[i];
                      final selected = selection.contains(item.id);
                      return MediaGridTile(
                        item: item,
                        selected: selected,
                        selectionMode: selectionMode,
                        onLongPress: () => _toggleSelect(ref, item.id),
                        onTap: () {
                          if (selectionMode) {
                            _toggleSelect(ref, item.id);
                          } else {
                            Navigator.of(context).pushNamed(
                              AppRoutes.itemDetail,
                              arguments: item,
                            );
                          }
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
      bottomSheet: selectionMode
          ? _RecoverBar(
              count: selection.length,
              onRecover: () {
                final chosen =
                    items.where((e) => selection.contains(e.id)).toList();
                if (chosen.isEmpty) return;
                Navigator.of(context)
                    .pushNamed(AppRoutes.recovery, arguments: chosen);
              },
            )
          : null,
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.theme});
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.image_search_outlined,
                size: 48, color: theme.colorScheme.onSurfaceVariant,),
            const SizedBox(height: 12),
            Text('Nothing matches these filters',
                style: theme.textTheme.titleMedium,),
            const SizedBox(height: 6),
            Text(
              'Try clearing the filters, or run a new scan with more sources '
              'enabled.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecoverBar extends StatelessWidget {
  const _RecoverBar({required this.count, required this.onRecover});

  final int count;
  final VoidCallback onRecover;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: EdgeInsets.fromLTRB(
          16, 12, 16, 12 + MediaQuery.of(context).padding.bottom,),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: FilledButton.icon(
        onPressed: onRecover,
        icon: const Icon(Icons.download_done_outlined),
        label: Text('Recover ($count)'),
      ),
    );
  }
}
