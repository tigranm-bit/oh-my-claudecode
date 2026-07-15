import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snap_rescue/models/recoverable_item.dart';
import 'package:snap_rescue/models/recovery_result.dart';
import 'package:snap_rescue/services/providers.dart';

import '../util/formatters.dart';
import '../util/source_presentation.dart';
import 'recovery_screen.dart';

/// Detail view for a single recoverable item: a preview, a metadata table, and
/// recovery actions. Each action opens the recovery flow with a preselected
/// destination.
class ItemDetailScreen extends ConsumerWidget {
  const ItemDetailScreen({super.key, required this.item});

  final RecoverableItem item;

  void _recover(BuildContext context, RecoveryDestination destination) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecoveryScreen(
          items: [item],
          initialDestination: destination,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final info = sourceInfo(item.source);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(mediaTypeLabel(item.type))),
      body: ListView(
        children: [
          _Preview(item: item),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Details', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                _MetaTable(rows: [
                  ('Type', mediaTypeLabel(item.type)),
                  ('Source', info.label),
                  (
                    item.filePath != null ? 'Path' : 'Location',
                    item.filePath != null
                        ? truncatePath(item.filePath!, max: 60)
                        : 'In your photo library'
                            '${item.assetId != null ? ' (asset ${item.assetId})' : ''}',
                  ),
                  ('Size', formatBytes(item.sizeBytes)),
                  ('Modified', formatDateTime(item.dateModified)),
                  ('In OS trash', item.isDeleted ? 'Yes' : 'No'),
                ],),
                const SizedBox(height: 24),
                Text('Recover this item', style: theme.textTheme.titleMedium),
                const SizedBox(height: 12),
                if (item.isDeleted)
                  _ActionButton(
                    icon: Icons.restore,
                    label: 'Restore in place',
                    subtitle: 'Ask the OS to move it out of the trash',
                    onTap: () =>
                        _recover(context, RecoveryDestination.trashRestore),
                  ),
                _ActionButton(
                  icon: Icons.photo_library_outlined,
                  label: 'Save to photo library',
                  subtitle: 'Copy into your gallery',
                  onTap: () => _recover(context, RecoveryDestination.gallery),
                ),
                _ActionButton(
                  icon: Icons.folder_open_outlined,
                  label: 'Export to a folder',
                  subtitle: 'Choose where to save a copy',
                  onTap: () => _recover(context, RecoveryDestination.folder),
                ),
                _ActionButton(
                  icon: Icons.ios_share,
                  label: 'Share',
                  subtitle: 'Send a copy to another app',
                  onTap: () => _recover(context, RecoveryDestination.share),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Preview extends ConsumerWidget {
  const _Preview({required this.item});

  final RecoverableItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    Widget content;
    if (item.thumbnail != null) {
      content = Image.memory(item.thumbnail!, fit: BoxFit.contain);
    } else {
      content = FutureBuilder<Uint8List?>(
        future: ref.read(mediaRepositoryProvider).thumbnailFor(item),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final bytes = snapshot.data;
          if (bytes == null || bytes.isEmpty) {
            return Center(
              child: Icon(mediaTypeIcon(item.type),
                  size: 64, color: scheme.onSurfaceVariant,),
            );
          }
          return Image.memory(bytes, fit: BoxFit.contain);
        },
      );
    }

    return Container(
      height: 300,
      width: double.infinity,
      color: scheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: content,
    );
  }
}

class _MetaTable extends StatelessWidget {
  const _MetaTable({required this.rows});

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 110,
                  child: Text(
                    row.$1,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
                Expanded(
                  child: Text(row.$2, style: theme.textTheme.bodyMedium),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Icon(icon),
        title: Text(label),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
