import 'package:flutter/material.dart';

/// UI-side permission state. Kept independent of any platform permission
/// package so the presentation layer has a stable, honest vocabulary. The
/// screen maps whatever the permission service returns onto these values.
enum PermissionUiStatus { unknown, granted, limited, denied, permanentlyDenied }

/// A single permission request card with an honest rationale.
///
/// SnapRescue only ever asks for access it will actually use, and the
/// [rationale] must describe the real, user-facing reason — never a claim that
/// the permission enables "recovering permanently deleted files".
class PermissionCard extends StatelessWidget {
  const PermissionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.rationale,
    required this.status,
    required this.onRequest,
    this.busy = false,
  });

  final IconData icon;
  final String title;
  final String rationale;
  final PermissionUiStatus status;
  final VoidCallback? onRequest;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: scheme.secondaryContainer,
                  foregroundColor: scheme.onSecondaryContainer,
                  child: Icon(icon),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(title,
                      style: Theme.of(context).textTheme.titleMedium,),
                ),
                _StatusChip(status: status),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              rationale,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 14),
            _action(context),
          ],
        ),
      ),
    );
  }

  Widget _action(BuildContext context) {
    if (busy) {
      return const Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 6),
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }
    switch (status) {
      case PermissionUiStatus.granted:
        return Row(
          children: [
            Icon(Icons.check, size: 18, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 6),
            const Text('Access granted'),
          ],
        );
      case PermissionUiStatus.limited:
        return Row(
          children: [
            Expanded(
              child: Text(
                'Limited access granted — SnapRescue will only see the items '
                'you selected.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            TextButton(onPressed: onRequest, child: const Text('Adjust')),
          ],
        );
      case PermissionUiStatus.permanentlyDenied:
        return OutlinedButton.icon(
          onPressed: onRequest,
          icon: const Icon(Icons.settings_outlined),
          label: const Text('Open Settings'),
        );
      case PermissionUiStatus.denied:
      case PermissionUiStatus.unknown:
        return FilledButton.tonal(
          onPressed: onRequest,
          child: const Text('Grant access'),
        );
    }
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final PermissionUiStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    late final String label;
    late final Color fg;
    late final Color bg;
    switch (status) {
      case PermissionUiStatus.granted:
        label = 'Granted';
        fg = scheme.onPrimaryContainer;
        bg = scheme.primaryContainer;
        break;
      case PermissionUiStatus.limited:
        label = 'Limited';
        fg = scheme.onTertiaryContainer;
        bg = scheme.tertiaryContainer;
        break;
      case PermissionUiStatus.denied:
      case PermissionUiStatus.permanentlyDenied:
        label = 'Denied';
        fg = scheme.onErrorContainer;
        bg = scheme.errorContainer;
        break;
      case PermissionUiStatus.unknown:
        label = 'Not set';
        fg = scheme.onSurfaceVariant;
        bg = scheme.surfaceContainerHighest;
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: Theme.of(context)
            .textTheme
            .labelSmall
            ?.copyWith(color: fg, fontWeight: FontWeight.w600),
      ),
    );
  }
}
