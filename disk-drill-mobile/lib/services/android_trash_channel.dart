import 'dart:io' show Platform;

import 'package:flutter/services.dart';

import '../models/recoverable_item.dart';

/// Dart side of the platform channel that talks to the OS-managed media trash.
///
/// Only Android 11+ (MediaStore trash bucket) is supported. Every method
/// degrades gracefully — returning empty/false/typed failure — when the
/// capability is unavailable (older Android, iOS, or channel error). It NEVER
/// fabricates trash contents. iOS has no app-accessible trash, so all calls
/// short-circuit to the unavailable path.
class AndroidTrashChannel {
  AndroidTrashChannel({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(channelName);

  /// The single MethodChannel name shared with the native side.
  static const String channelName = 'snap_rescue/trash';

  final MethodChannel _channel;

  /// Whether the current device exposes a queryable media trash.
  Future<bool> isTrashQuerySupported() async {
    if (!Platform.isAndroid) return false;
    try {
      final supported =
          await _channel.invokeMethod<bool>('isTrashQuerySupported');
      return supported ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Queries the OS trash bucket for trashed media.
  ///
  /// Returns an empty list on iOS, older Android, or any channel error. Never
  /// throws for "unavailable" — only unexpected shapes are guarded.
  Future<List<RecoverableItem>> queryTrashedMedia() async {
    if (!Platform.isAndroid) return const [];
    try {
      final raw =
          await _channel.invokeListMethod<Map<dynamic, dynamic>>('queryTrash');
      if (raw == null) return const [];
      return raw
          .map(_itemFromMap)
          .whereType<RecoverableItem>()
          .toList(growable: false);
    } on PlatformException {
      return const [];
    } on MissingPluginException {
      return const [];
    }
  }

  /// Requests the OS to untrash [contentUri] via MediaStore.createTrashRequest
  /// with trashed=false. The native side surfaces the system consent dialog and
  /// returns whether the user approved.
  ///
  /// Returns false on any unavailable/denied path instead of throwing.
  Future<bool> requestUntrash(String contentUri) async {
    if (!Platform.isAndroid) return false;
    try {
      final approved = await _channel.invokeMethod<bool>(
        'requestUntrash',
        <String, dynamic>{'uri': contentUri},
      );
      return approved ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  RecoverableItem? _itemFromMap(Map<dynamic, dynamic> map) {
    final uri = map['uri'] as String?;
    if (uri == null) return null;
    final mimeType = (map['mimeType'] as String?) ?? '';
    final type =
        mimeType.startsWith('video') ? MediaType.video : MediaType.photo;
    final size = (map['size'] as num?)?.toInt() ?? 0;
    final dateMillis = (map['dateModified'] as num?)?.toInt() ?? 0;
    return RecoverableItem(
      id: 'trash:$uri',
      type: type,
      source: RecoverySource.osTrash,
      filePath: uri,
      sizeBytes: size,
      dateModified: DateTime.fromMillisecondsSinceEpoch(dateMillis),
      isDeleted: true,
    );
  }
}
