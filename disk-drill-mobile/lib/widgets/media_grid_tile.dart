import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:snap_rescue/models/recoverable_item.dart';
import 'package:snap_rescue/services/providers.dart';

import '../util/source_presentation.dart';

/// A single tile in the results grid: thumbnail, a source badge, a "trashed"
/// indicator, and a selection checkbox when in multi-select mode.
///
/// Thumbnails are shown from [RecoverableItem.thumbnail] when present, and
/// otherwise loaded on demand via [mediaRepositoryProvider].thumbnailFor.
class MediaGridTile extends ConsumerWidget {
  const MediaGridTile({
    super.key,
    required this.item,
    required this.selected,
    required this.selectionMode,
    required this.onTap,
    required this.onLongPress,
  });

  final RecoverableItem item;
  final bool selected;
  final bool selectionMode;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final info = sourceInfo(item.source);

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 3 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _Thumbnail(item: item),
            // Bottom gradient for legibility of badges.
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.center,
                    colors: [Colors.black.withValues(alpha: 0.45), Colors.transparent],
                  ),
                ),
              ),
            ),
            if (item.type == MediaType.video)
              const Positioned(
                right: 6,
                top: 6,
                child: Icon(Icons.play_circle_fill,
                    color: Colors.white, size: 22,),
              ),
            Positioned(
              left: 6,
              bottom: 6,
              child: _Badge(
                icon: info.icon,
                label: info.shortLabel,
                color: sourceBadgeColor(item.source, scheme),
              ),
            ),
            if (item.isDeleted)
              Positioned(
                left: 6,
                top: 6,
                child: _Badge(
                  icon: Icons.delete_outline,
                  label: 'Trashed',
                  color: scheme.error,
                ),
              ),
            if (selectionMode)
              Positioned(
                right: 6,
                bottom: 6,
                child: Container(
                  decoration: BoxDecoration(
                    color: selected ? scheme.primary : Colors.black45,
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(2),
                  child: Icon(
                    selected ? Icons.check : Icons.circle_outlined,
                    size: 20,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Thumbnail extends ConsumerWidget {
  const _Thumbnail({required this.item});

  final RecoverableItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (item.thumbnail != null) {
      return Image.memory(item.thumbnail!, fit: BoxFit.cover);
    }
    return FutureBuilder<Uint8List?>(
      future: ref.read(mediaRepositoryProvider).thumbnailFor(item),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _Placeholder(loading: true);
        }
        final bytes = snapshot.data;
        if (bytes == null || bytes.isEmpty) {
          return _Placeholder(icon: mediaTypeIcon(item.type));
        }
        return Image.memory(bytes, fit: BoxFit.cover);
      },
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({this.loading = false, this.icon});

  final bool loading;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Center(
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(icon ?? Icons.image_outlined,
                color: scheme.onSurfaceVariant,),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
