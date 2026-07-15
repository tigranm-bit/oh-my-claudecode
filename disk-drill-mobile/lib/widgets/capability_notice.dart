import 'package:flutter/material.dart';

/// Honest, non-negotiable disclosure of what SnapRescue can and cannot do.
///
/// This widget exists so the app never overpromises. SnapRescue recovers the
/// user's OWN media that the operating system still exposes through its public
/// APIs (media store, OS trash/recently-deleted where allowed, app-accessible
/// caches, and folders the user grants). It is NOT a forensic tool: it cannot
/// read another app's private data and cannot carve or "undelete" bytes the OS
/// has already reclaimed.
///
/// Use [compact] for a slim persistent strip (e.g. on the results screen) and
/// the full form for onboarding.
class CapabilityNotice extends StatelessWidget {
  const CapabilityNotice({super.key, this.compact = false});

  final bool compact;

  static const List<String> _can = [
    'Find your own photos & videos still known to your device',
    'Restore items from the OS trash / recently-deleted (where the OS allows)',
    'Recover media from app-accessible caches and folders you choose',
    'Do everything on-device — nothing is uploaded anywhere',
  ];

  static const List<String> _cannot = [
    'Access other apps’ private data or protected storage',
    'Forensically "undelete" files the system has already erased',
    'Recover from a device you have not unlocked and granted access to',
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (compact) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        color: scheme.surfaceContainerHighest,
        child: Row(
          children: [
            Icon(Icons.verified_user_outlined,
                size: 18, color: scheme.primary,),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Recovers only your own device media via the OS. '
                'No forensic undelete.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      );
    }

    return Card(
      color: scheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.verified_user_outlined, color: scheme.primary),
                const SizedBox(width: 10),
                Text(
                  'What SnapRescue can & can’t do',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 14),
            ..._can.map((t) => _line(context, t, positive: true)),
            const SizedBox(height: 6),
            ..._cannot.map((t) => _line(context, t, positive: false)),
          ],
        ),
      ),
    );
  }

  Widget _line(BuildContext context, String text, {required bool positive}) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            positive ? Icons.check_circle_outline : Icons.block,
            size: 18,
            color: positive ? scheme.primary : scheme.error,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
