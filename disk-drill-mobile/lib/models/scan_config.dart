import 'recoverable_item.dart';

/// Immutable configuration describing what a scan should cover.
///
/// [enabledSources] selects which discovery lanes run. [userFolders] holds the
/// absolute paths of folders the user explicitly granted (SAF / file_picker),
/// which are swept during the userFolderSweep stage. [mediaTypes] restricts the
/// gallery index to photos, videos, or both.
class ScanConfig {
  const ScanConfig({
    this.enabledSources = const {
      RecoverySource.gallery,
      RecoverySource.osTrash,
      RecoverySource.appCache,
      RecoverySource.userFolder,
    },
    this.userFolders = const [],
    this.mediaTypes = const {MediaType.photo, MediaType.video},
  });

  /// Which recovery sources are enabled for this scan.
  final Set<RecoverySource> enabledSources;

  /// Absolute paths of user-granted folders to sweep.
  final List<String> userFolders;

  /// Which media types to index.
  final Set<MediaType> mediaTypes;

  bool isSourceEnabled(RecoverySource source) =>
      enabledSources.contains(source);

  ScanConfig copyWith({
    Set<RecoverySource>? enabledSources,
    List<String>? userFolders,
    Set<MediaType>? mediaTypes,
  }) {
    return ScanConfig(
      enabledSources: enabledSources ?? this.enabledSources,
      userFolders: userFolders ?? this.userFolders,
      mediaTypes: mediaTypes ?? this.mediaTypes,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ScanConfig &&
        _setEquals(other.enabledSources, enabledSources) &&
        _listEquals(other.userFolders, userFolders) &&
        _setEquals(other.mediaTypes, mediaTypes);
  }

  @override
  int get hashCode => Object.hash(
        Object.hashAllUnordered(enabledSources),
        Object.hashAll(userFolders),
        Object.hashAllUnordered(mediaTypes),
      );
}

bool _setEquals<T>(Set<T> a, Set<T> b) =>
    a.length == b.length && a.containsAll(b);

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
