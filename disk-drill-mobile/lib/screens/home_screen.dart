import 'dart:io' show Platform;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snap_rescue/models/recoverable_item.dart';
import 'package:snap_rescue/services/providers.dart';

import '../app_router.dart';
import '../util/formatters.dart';
import '../util/source_presentation.dart';

/// Home screen: choose which sources to scan, add folders, and start a scan.
///
/// The scan itself is driven by `scanControllerProvider.run()`, which streams
/// progress into `scanProgressProvider` and results into `resultsProvider`.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  /// Whether a source can be scanned on this platform, plus an honest reason
  /// when it cannot. iOS does not expose "Recently Deleted" to third-party
  /// apps, so we never present a fake OS-trash source there.
  static ({bool available, String? reason}) _availability(
      RecoverySource source,) {
    switch (source) {
      case RecoverySource.osTrash:
        if (Platform.isIOS) {
          return (
            available: false,
            reason:
                'iOS does not let apps read “Recently Deleted”. Open the Photos '
                'app → Albums → Recently Deleted to restore those items '
                'yourself.',
          );
        }
        return (available: true, reason: null);
      case RecoverySource.gallery:
      case RecoverySource.appCache:
      case RecoverySource.userFolder:
        return (available: true, reason: null);
    }
  }

  Future<void> _addFolder(BuildContext context, WidgetRef ref) async {
    final path = await FilePicker.platform.getDirectoryPath();
    if (path == null) return;
    final config = ref.read(scanConfigProvider);
    if (config.userFolders.contains(path)) return;
    ref.read(scanConfigProvider.notifier).state = config.copyWith(
      enabledSources: {...config.enabledSources, RecoverySource.userFolder},
      userFolders: [...config.userFolders, path],
    );
  }

  void _removeFolder(WidgetRef ref, String path) {
    final config = ref.read(scanConfigProvider);
    ref.read(scanConfigProvider.notifier).state = config.copyWith(
      userFolders: config.userFolders.where((p) => p != path).toList(),
    );
  }

  void _toggle(WidgetRef ref, RecoverySource source, bool on) {
    final config = ref.read(scanConfigProvider);
    final next = {...config.enabledSources};
    if (on) {
      next.add(source);
    } else {
      next.remove(source);
    }
    ref.read(scanConfigProvider.notifier).state =
        config.copyWith(enabledSources: next);
  }

  void _startScan(BuildContext context, WidgetRef ref) {
    // Reset any stale progress so the scan screen doesn't briefly read a prior
    // "done" state and auto-skip to results.
    ref.read(scanProgressProvider.notifier).state = null;
    // Fire-and-forget: the controller streams progress into the providers the
    // scan screen watches. Errors are surfaced there via the progress state.
    ref.read(scanControllerProvider).run().catchError((_) {});
    Navigator.of(context).pushNamed(AppRoutes.scan);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(scanConfigProvider);
    final theme = Theme.of(context);
    final hasEnabled = config.enabledSources.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('SnapRescue'),
        actions: [
          IconButton(
            tooltip: 'About recovery',
            icon: const Icon(Icons.info_outline),
            onPressed: () => Navigator.of(context)
                .pushReplacementNamed(AppRoutes.onboarding),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          Text('Where should we look?', style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            'Pick the places to search for your lost photos and videos.',
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          for (final source in RecoverySource.values)
            _SourceTile(
              source: source,
              enabled: config.enabledSources.contains(source),
              availability: _availability(source),
              onChanged: (v) => _toggle(ref, source, v),
            ),
          const SizedBox(height: 8),
          _FoldersSection(
            folders: config.userFolders,
            onAdd: () => _addFolder(context, ref),
            onRemove: (p) => _removeFolder(ref, p),
          ),
        ],
      ),
      bottomSheet: _StartBar(
        enabled: hasEnabled,
        onStart: () => _startScan(context, ref),
      ),
    );
  }
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({
    required this.source,
    required this.enabled,
    required this.availability,
    required this.onChanged,
  });

  final RecoverySource source;
  final bool enabled;
  final ({bool available, String? reason}) availability;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final info = sourceInfo(source);
    final scheme = Theme.of(context).colorScheme;
    final unavailable = !availability.available;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Column(
          children: [
            SwitchListTile(
              value: enabled && !unavailable,
              onChanged: unavailable ? null : onChanged,
              secondary: Icon(info.icon,
                  color: unavailable ? scheme.outline : scheme.primary,),
              title: Text(info.label),
              subtitle: Text(info.description),
              isThreeLine: true,
            ),
            if (unavailable && availability.reason != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, size: 18, color: scheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Not available on this device. ${availability.reason!}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FoldersSection extends StatelessWidget {
  const _FoldersSection({
    required this.folders,
    required this.onAdd,
    required this.onRemove,
  });

  final List<String> folders;
  final VoidCallback onAdd;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.create_new_folder_outlined,
                    color: theme.colorScheme.secondary,),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('My folders', style: theme.textTheme.titleMedium),
                ),
                TextButton.icon(
                  onPressed: onAdd,
                  icon: const Icon(Icons.add),
                  label: const Text('Add folder'),
                ),
              ],
            ),
            if (folders.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'No folders added. Add a folder to include it in the scan — '
                  'the system will ask you to pick exactly which one.',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              )
            else
              ...folders.map(
                (p) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.folder_outlined),
                  title: Text(truncatePath(p, max: 40),
                      overflow: TextOverflow.ellipsis,),
                  trailing: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => onRemove(p),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StartBar extends StatelessWidget {
  const _StartBar({required this.enabled, required this.onStart});

  final bool enabled;
  final VoidCallback onStart;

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
        onPressed: enabled ? onStart : null,
        icon: const Icon(Icons.search),
        label: Text(enabled ? 'Start scan' : 'Select at least one source'),
      ),
    );
  }
}
