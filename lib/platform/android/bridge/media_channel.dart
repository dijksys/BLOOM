import 'package:flutter/services.dart';

import '../../../core/constants/app_constants.dart';

/// Cliente Dart del canal nativo de BLOOM (MediaStore, permisos, metadatos).
class MediaChannel {
  MediaChannel({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(AppConstants.mediaChannel);

  final MethodChannel _channel;

  Future<String> checkPermission() async {
    return await _channel.invokeMethod<String>('checkPermission') ?? 'denied';
  }

  Future<String> requestPermission() async {
    return await _channel.invokeMethod<String>('requestPermission') ?? 'denied';
  }

  Future<void> openAppSettings() =>
      _channel.invokeMethod<void>('openAppSettings');

  /// Nivel de API de Android (para adaptar la vista compacta de la
  /// notificación en versiones anteriores a Android 13).
  Future<int?> androidSdkInt() => _channel.invokeMethod<int>('androidSdkInt');

  Future<List<Map<String, Object?>>> scanAudio() async {
    final result = await _channel.invokeListMethod<Map<Object?, Object?>>(
      'scanAudio',
    );
    if (result == null) return const [];
    return result
        .map(
          (entry) => entry.map((key, value) => MapEntry(key.toString(), value)),
        )
        .toList();
  }

  Future<Map<String, Object?>?> technicalMetadata(String contentUri) async {
    final result = await _channel.invokeMapMethod<Object?, Object?>(
      'technicalMetadata',
      {'uri': contentUri},
    );
    if (result == null) return null;
    return result.map((key, value) => MapEntry(key.toString(), value));
  }

  Future<String?> loadArtwork({
    required String contentUri,
    required String cacheKey,
  }) {
    return _channel.invokeMethod<String>('artwork', {
      'uri': contentUri,
      'key': cacheKey,
    });
  }
}
