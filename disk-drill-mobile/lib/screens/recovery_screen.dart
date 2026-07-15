import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snap_rescue/models/recoverable_item.dart';
import 'package:snap_rescue/models/recovery_result.dart';
import 'package:snap_rescue/services/providers.dart';

import '../app_router.dart';
import '../util/formatters.dart';
import '../util/source_presentation.dart';

/// Recovery flow: pick a destination, then watch per-item progress. Results are
/// reported per item — never all-or-nothing — with a final summary.
///
/// Drives [RecoveryService] directly: [restoreFromTrash] / [saveToGallery] are
/// invoked per item for live progress; [shareItems] and [exportToFolder] are
/// batch operations whose outcome is reflected across the rows.
class RecoveryScreen extends ConsumerStatefulWidget {
  const RecoveryScreen({
    super.key,
    required this.items,
    this.initialDestination,
  });

  final List<RecoverableItem> items;
  final RecoveryDestination? initialDestination;

  @override
  ConsumerState<RecoveryScreen> createState() => _RecoveryScreenState();
}

enum _ItemPhase { pending, inProgress, success, failure }

class _RecoveryScreenState extends ConsumerState<RecoveryScreen> {
  late RecoveryDestination? _destination = widget.initialDestination;
  bool _running = false;
  bool _finished = false;

  late final Map<String, _ItemPhase> _phase = {
    for (final i in widget.items) i.id: _ItemPhase.pending,
  };
  final Map<String, String?> _messages = {};

  bool get _anyTrashed => widget.items.any((i) => i.isDeleted);

  bool _isEnabled(RecoveryDestination d) {
    if (d == RecoveryDestination.trashRestore) return _anyTrashed;
    return true;
  }

  void _apply(RecoverableItem item, RecoveryResult result) {
    setState(() {
      _phase[item.id] =
          result.success ? _ItemPhase.success : _ItemPhase.failure;
      _messages[item.id] = result.message;
    });
  }

  Future<void> _run() async {
    final destination = _destination;
    if (destination == null || _running) return;

    // Folder export needs a target directory chosen up front.
    String? folderUri;
    if (destination == RecoveryDestination.folder) {
      folderUri = await FilePicker.platform.getDirectoryPath();
      if (folderUri == null) return; // Cancelled — stay on the chooser.
    }

    setState(() => _running = true);
    final service = ref.read(recoveryServiceProvider);

    switch (destination) {
      case RecoveryDestination.trashRestore:
        for (final item in widget.items) {
          setState(() => _phase[item.id] = _ItemPhase.inProgress);
          try {
            _apply(item, await service.restoreFromTrash(item));
          } catch (e) {
            _apply(item, RecoveryResult.failure(item, '$e'));
          }
        }
        break;
      case RecoveryDestination.gallery:
        for (final item in widget.items) {
          setState(() => _phase[item.id] = _ItemPhase.inProgress);
          try {
            _apply(item, await service.saveToGallery(item));
          } catch (e) {
            _apply(item, RecoveryResult.failure(item, '$e'));
          }
        }
        break;
      case RecoveryDestination.share:
        for (final item in widget.items) {
          setState(() => _phase[item.id] = _ItemPhase.inProgress);
        }
        try {
          await service.shareItems(widget.items);
          for (final item in widget.items) {
            _apply(item, RecoveryResult.ok(item, message: 'Shared a copy.'));
          }
        } catch (e) {
          for (final item in widget.items) {
            _apply(item, RecoveryResult.failure(item, '$e'));
          }
        }
        break;
      case RecoveryDestination.folder:
        for (final item in widget.items) {
          setState(() => _phase[item.id] = _ItemPhase.inProgress);
        }
        var ok = false;
        String? message;
        try {
          final result = await service.exportToFolder(widget.items, folderUri!);
          ok = result.success;
          message = result.message;
        } catch (e) {
          message = '$e';
        }
        for (final item in widget.items) {
          _apply(
            item,
            ok
                ? RecoveryResult.ok(item, message: message)
                : RecoveryResult.failure(item, message ?? 'Export failed.'),
          );
        }
        break;
    }

    if (!mounted) return;
    setState(() {
      _running = false;
      _finished = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final showProgress = _running || _finished;

    return Scaffold(
      appBar: AppBar(
        title: Text('Recover ${widget.items.length} '
            '${widget.items.length == 1 ? "item" : "items"}'),
        automaticallyImplyLeading: !_running,
      ),
      body: showProgress ? _buildProgress(theme) : _buildChooser(theme),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: _buildBottomButton(),
        ),
      ),
    );
  }

  Widget _buildBottomButton() {
    if (_finished) {
      return FilledButton(
        onPressed: () => Navigator.of(context).popUntil(
          (r) => r.settings.name == AppRoutes.results || r.isFirst,
        ),
        child: const Text('Done'),
      );
    }
    if (_running) {
      return const FilledButton(
        onPressed: null,
        child: Text('Recovering…'),
      );
    }
    return FilledButton.icon(
      onPressed: _destination == null ? null : _run,
      icon: const Icon(Icons.play_arrow),
      label: Text(
        _destination == null
            ? 'Choose a destination'
            : 'Recover ${widget.items.length} '
                '${widget.items.length == 1 ? "item" : "items"}',
      ),
    );
  }

  Widget _buildChooser(ThemeData theme) {
    return RadioGroup<RecoveryDestination>(
      groupValue: _destination,
      onChanged: (v) {
        if (v != null && _isEnabled(v)) {
          setState(() => _destination = v);
        }
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Where should recovered copies go?',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Each item is recovered independently — you’ll see a per-item result '
            'at the end.',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          _destinationTile(
            RecoveryDestination.trashRestore,
            Icons.restore,
            'Restore in place',
            _anyTrashed
                ? 'Move trashed items back with the OS’s approval'
                : 'Only available for items currently in the OS trash',
          ),
          _destinationTile(
            RecoveryDestination.gallery,
            Icons.photo_library_outlined,
            'Save to photo library',
            'Copy the items into your gallery',
          ),
          _destinationTile(
            RecoveryDestination.folder,
            Icons.folder_open_outlined,
            'Export to a folder',
            'Pick a folder to save copies into',
          ),
          _destinationTile(
            RecoveryDestination.share,
            Icons.ios_share,
            'Share',
            'Send copies to another app',
          ),
        ],
      ),
    );
  }

  Widget _destinationTile(
    RecoveryDestination dest,
    IconData icon,
    String title,
    String subtitle,
  ) {
    final enabled = _isEnabled(dest);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: RadioListTile<RecoveryDestination>(
        value: dest,
        enabled: enabled,
        secondary: Icon(icon),
        title: Text(title),
        subtitle: Text(subtitle),
      ),
    );
  }

  Widget _buildProgress(ThemeData theme) {
    final total = widget.items.length;
    final done = _phase.values
        .where((p) => p == _ItemPhase.success || p == _ItemPhase.failure)
        .length;
    final succeeded =
        _phase.values.where((p) => p == _ItemPhase.success).length;
    final failed = _phase.values.where((p) => p == _ItemPhase.failure).length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_finished)
          Card(
            color: failed == 0
                ? theme.colorScheme.primaryContainer
                : theme.colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(
                    failed == 0 ? Icons.check_circle : Icons.info_outline,
                    color: failed == 0
                        ? theme.colorScheme.onPrimaryContainer
                        : theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '$succeeded of $total recovered'
                      '${failed > 0 ? ' · $failed could not be recovered' : ''}.',
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LinearProgressIndicator(
                  value: total == 0 ? null : done / total,
                ),
                const SizedBox(height: 8),
                Text(
                  'Recovering $done of $total…',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        ...widget.items.map(
          (item) => _ProgressRow(
            item: item,
            phase: _phase[item.id] ?? _ItemPhase.pending,
            message: _messages[item.id],
          ),
        ),
      ],
    );
  }
}

class _ProgressRow extends StatelessWidget {
  const _ProgressRow({
    required this.item,
    required this.phase,
    required this.message,
  });

  final RecoverableItem item;
  final _ItemPhase phase;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget leading;
    switch (phase) {
      case _ItemPhase.pending:
        leading = Icon(Icons.schedule, color: scheme.onSurfaceVariant);
        break;
      case _ItemPhase.inProgress:
        leading = const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        );
        break;
      case _ItemPhase.success:
        leading = Icon(Icons.check_circle, color: scheme.primary);
        break;
      case _ItemPhase.failure:
        leading = Icon(Icons.error_outline, color: scheme.error);
        break;
    }

    final title = item.filePath != null
        ? truncatePath(item.filePath!, max: 40)
        : '${mediaTypeLabel(item.type)} · ${formatDate(item.dateModified)}';

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: SizedBox(width: 24, child: Center(child: leading)),
      title: Text(title, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        message ??
            '${sourceInfo(item.source).shortLabel} · ${formatBytes(item.sizeBytes)}',
        style: TextStyle(
          color: phase == _ItemPhase.failure ? scheme.error : null,
        ),
      ),
    );
  }
}
