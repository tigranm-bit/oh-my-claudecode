import 'dart:io' show Platform;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import 'android_trash_channel.dart';

/// Coarse description of how much media the app can currently see.
enum MediaAccessLevel {
  /// Full read access to the media library.
  full,

  /// Partial / "Selected photos" access (Android 14+ / iOS limited).
  limited,

  /// No media access.
  denied,
}

/// Thin wrapper around permission_handler + platform checks.
///
/// This service NEVER requests broad-storage powers. It requests only scoped
/// media permissions (photos/videos). It does not request, and the app does not
/// declare, MANAGE_EXTERNAL_STORAGE or WRITE_EXTERNAL_STORAGE.
class PermissionService {
  PermissionService({
    DeviceInfoPlugin? deviceInfo,
    AndroidTrashChannel? trashChannel,
  })  : _deviceInfo = deviceInfo ?? DeviceInfoPlugin(),
        _trashChannel = trashChannel ?? AndroidTrashChannel();

  final DeviceInfoPlugin _deviceInfo;
  final AndroidTrashChannel _trashChannel;

  /// Requests scoped media access appropriate to the platform + OS version.
  ///
  /// Android 13+ (SDK 33+): READ_MEDIA_IMAGES / READ_MEDIA_VIDEO (via `photos`).
  /// Android <=12: READ_EXTERNAL_STORAGE (via `storage`, maxSdk 32 in manifest).
  /// iOS: photo library.
  Future<PermissionStatus> requestMediaAccess() async {
    if (Platform.isAndroid) {
      final sdk = await _androidSdkInt();
      if (sdk >= 33) {
        final photos = await Permission.photos.request();
        final videos = await Permission.videos.request();
        // Report the strongest of the two scoped grants.
        return _strongest(photos, videos);
      }
      return Permission.storage.request();
    }
    // iOS and others.
    return Permission.photos.request();
  }

  /// Convenience adapter over [requestMediaAccess] that returns whether media
  /// is now usable (full OR limited "Selected photos" access both count as
  /// granted-enough to proceed). Provided for the onboarding flow.
  Future<bool> requestMediaPermission() async {
    final status = await requestMediaAccess();
    return status.isGranted || status == PermissionStatus.limited;
  }

  /// Resolves the coarse access level currently granted.
  Future<MediaAccessLevel> currentAccessLevel() async {
    if (Platform.isAndroid) {
      final sdk = await _androidSdkInt();
      if (sdk >= 33) {
        final photos = await Permission.photos.status;
        final videos = await Permission.videos.status;
        return _levelFor(_strongest(photos, videos));
      }
      return _levelFor(await Permission.storage.status);
    }
    return _levelFor(await Permission.photos.status);
  }

  /// Whether the OS-managed media trash can be queried on this device.
  ///
  /// Only Android 11+ (SDK 30+) exposes the MediaStore trash bucket. iOS has no
  /// app-accessible trash, so this is always false there.
  Future<bool> canQueryAndroidTrash() async {
    if (!Platform.isAndroid) return false;
    final sdk = await _androidSdkInt();
    if (sdk < 30) return false;
    return _trashChannel.isTrashQuerySupported();
  }

  /// Opens the OS settings surface used to grant the optional MANAGE_MEDIA
  /// capability (Android 12+). No-op on unsupported platforms; falls back to the
  /// app settings page.
  Future<void> openManageMediaSettings() async {
    await openAppSettings();
  }

  Future<int> _androidSdkInt() async {
    if (!Platform.isAndroid) return 0;
    final info = await _deviceInfo.androidInfo;
    return info.version.sdkInt;
  }

  static PermissionStatus _strongest(PermissionStatus a, PermissionStatus b) {
    int rank(PermissionStatus s) {
      if (s.isGranted) return 3;
      if (s == PermissionStatus.limited) return 2;
      if (s.isRestricted) return 1;
      return 0;
    }

    return rank(a) >= rank(b) ? a : b;
  }

  static MediaAccessLevel _levelFor(PermissionStatus status) {
    if (status.isGranted) return MediaAccessLevel.full;
    if (status == PermissionStatus.limited) return MediaAccessLevel.limited;
    return MediaAccessLevel.denied;
  }
}
