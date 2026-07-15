import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snap_rescue/services/providers.dart';

import '../app_router.dart';
import '../widgets/capability_notice.dart';
import '../widgets/permission_card.dart';

/// First-run screen: explains the app honestly, shows the capability notice,
/// and lets the user grant media access (or continue with limited access).
///
/// Assumes `permissionServiceProvider` exposes
/// `Future<bool> requestMediaPermission()`. If the real service returns a richer
/// status (e.g. a limited/denied enum) map it onto [PermissionUiStatus] here.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  PermissionUiStatus _mediaStatus = PermissionUiStatus.unknown;
  bool _requesting = false;

  Future<void> _requestMedia() async {
    setState(() => _requesting = true);
    var granted = false;
    try {
      granted = await ref.read(permissionServiceProvider).requestMediaPermission();
    } catch (_) {
      granted = false;
    }
    if (!mounted) return;
    setState(() {
      _requesting = false;
      _mediaStatus =
          granted ? PermissionUiStatus.granted : PermissionUiStatus.denied;
    });
  }

  void _continue() {
    Navigator.of(context).pushReplacementNamed(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.restore_from_trash_outlined,
                      color: scheme.onPrimaryContainer, size: 30,),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('SnapRescue',
                          style: theme.textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w700),),
                      Text(
                        'Find your own lost photos & videos',
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              'SnapRescue searches the places your device still keeps media you '
              'may have lost — your gallery, the OS trash, app-accessible '
              'caches, and folders you choose — and helps you get it back. '
              'Everything runs on this device.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 20),
            const CapabilityNotice(),
            const SizedBox(height: 24),
            Text('Access SnapRescue needs',
                style: theme.textTheme.titleMedium,),
            const SizedBox(height: 12),
            PermissionCard(
              icon: Icons.photo_library_outlined,
              title: 'Photos & videos',
              rationale:
                  'Lets SnapRescue read your media library and the OS trash so '
                  'it can list items you can restore. We only read your own '
                  'media — never another app’s data.',
              status: _mediaStatus,
              busy: _requesting,
              onRequest: _requestMedia,
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.folder_open_outlined, color: scheme.secondary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Folders are asked for one at a time',
                              style: theme.textTheme.titleSmall,),
                          const SizedBox(height: 6),
                          Text(
                            'SnapRescue does NOT request broad storage access. '
                            'When you add a folder on the next screen, the '
                            'system asks you to pick exactly which one — nothing '
                            'else is ever read.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _continue,
              child: const Text('Continue'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _continue,
              child: const Text('Continue with limited access'),
            ),
            const SizedBox(height: 8),
            Text(
              'You can change access any time in your system settings.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
