import '../../../features/music_library/domain/song.dart';
import '../bridge/media_channel.dart';
import 'device_audio_library.dart';

/// Implementación Android basada en MediaStore + MediaMetadataRetriever.
class AndroidDeviceAudioLibrary implements DeviceAudioLibrary, ArtworkProvider {
  AndroidDeviceAudioLibrary(this._channel);

  final MediaChannel _channel;
  final Map<String, Future<String?>> _artworkCache = {};

  @override
  Future<AudioPermissionStatus> checkPermission() async {
    return _parseStatus(await _channel.checkPermission());
  }

  @override
  Future<AudioPermissionStatus> requestPermission() async {
    return _parseStatus(await _channel.requestPermission());
  }

  @override
  Future<void> openAppSettings() => _channel.openAppSettings();

  @override
  Future<List<ScannedSong>> scanAudio() async {
    final rows = await _channel.scanAudio();
    return rows.map(_mapScannedSong).toList();
  }

  @override
  Future<String?> loadArtwork({
    required String contentUri,
    required String cacheKey,
  }) {
    return artworkPath(contentUri: contentUri, cacheKey: cacheKey);
  }

  @override
  Future<String?> artworkPath({
    required String contentUri,
    required String cacheKey,
  }) {
    final key = '$cacheKey|$contentUri';
    return _artworkCache.putIfAbsent(key, () async {
      try {
        return await _channel.loadArtwork(
          contentUri: contentUri,
          cacheKey: cacheKey,
        );
      } catch (_) {
        return null;
      }
    });
  }

  AudioPermissionStatus _parseStatus(String value) {
    return switch (value) {
      'granted' => AudioPermissionStatus.granted,
      'permanentlyDenied' => AudioPermissionStatus.permanentlyDenied,
      _ => AudioPermissionStatus.denied,
    };
  }

  ScannedSong _mapScannedSong(Map<String, Object?> row) {
    String? text(String key) {
      final value = row[key];
      if (value is! String) return null;
      final trimmed = value.trim();
      if (trimmed.isEmpty || trimmed == '<unknown>') return null;
      return trimmed;
    }

    int? integer(String key) {
      final value = row[key];
      if (value is int) return value;
      if (value is num) return value.toInt();
      return null;
    }

    final fileName = text('fileName');
    final title = text('title') ?? fileName ?? 'Audio sin título';
    final artist = text('artist') ?? 'Artista desconocido';
    return ScannedSong(
      sourceId: (row['sourceId'] ?? '').toString(),
      contentUri: (row['contentUri'] ?? '').toString(),
      title: title,
      artist: artist,
      album: text('album'),
      albumArtist: text('albumArtist'),
      fileName: fileName,
      durationMs: integer('durationMs'),
      mimeType: text('mimeType'),
      fileSize: integer('fileSize'),
      modifiedAt: integer('modifiedAt'),
      albumArtUri: text('albumArtUri'),
    );
  }
}
