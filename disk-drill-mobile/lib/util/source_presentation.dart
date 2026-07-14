import 'package:flutter/material.dart';
import 'package:snap_rescue/models/recoverable_item.dart';

/// Presentation metadata for a [RecoverySource]. Centralized so every screen
/// (home toggles, filter chips, tiles, detail) speaks about sources
/// identically and honestly.
class SourceInfo {
  const SourceInfo({
    required this.label,
    required this.shortLabel,
    required this.icon,
    required this.description,
  });

  final String label;
  final String shortLabel;
  final IconData icon;
  final String description;
}

SourceInfo sourceInfo(RecoverySource source) {
  switch (source) {
    case RecoverySource.gallery:
      return const SourceInfo(
        label: 'Photo gallery',
        shortLabel: 'Gallery',
        icon: Icons.photo_library_outlined,
        description:
            'Media the OS still indexes in your photo library, including '
            'items you may have lost track of.',
      );
    case RecoverySource.osTrash:
      return const SourceInfo(
        label: 'OS trash / recently deleted',
        shortLabel: 'OS Trash',
        icon: Icons.delete_outline,
        description:
            'Items the operating system is holding in its trash bucket and '
            'can restore with your consent.',
      );
    case RecoverySource.appCache:
      return const SourceInfo(
        label: 'App-accessible caches',
        shortLabel: 'Caches',
        icon: Icons.folder_zip_outlined,
        description:
            'Temporary and cache folders SnapRescue is allowed to read, where '
            'copies of media sometimes linger.',
      );
    case RecoverySource.userFolder:
      return const SourceInfo(
        label: 'My folders',
        shortLabel: 'My folders',
        icon: Icons.create_new_folder_outlined,
        description:
            'Folders you explicitly pick and grant access to. Nothing outside '
            'them is ever read.',
      );
  }
}

IconData mediaTypeIcon(MediaType type) =>
    type == MediaType.video ? Icons.videocam_outlined : Icons.image_outlined;

String mediaTypeLabel(MediaType type) =>
    type == MediaType.video ? 'Video' : 'Photo';

Color sourceBadgeColor(RecoverySource source, ColorScheme scheme) {
  switch (source) {
    case RecoverySource.gallery:
      return scheme.primary;
    case RecoverySource.osTrash:
      return scheme.error;
    case RecoverySource.appCache:
      return scheme.tertiary;
    case RecoverySource.userFolder:
      return scheme.secondary;
  }
}
