import '../../../features/music_library/domain/song.dart';

/// Estado del permiso de acceso al audio compartido.
enum AudioPermissionStatus { granted, denied, permanentlyDenied }

/// Descubrimiento de audio y permisos del dispositivo.
abstract interface class DeviceAudioLibrary {
  Future<AudioPermissionStatus> checkPermission();

  Future<AudioPermissionStatus> requestPermission();

  Future<void> openAppSettings();

  /// Devuelve las pistas de música expuestas por MediaStore.
  Future<List<ScannedSong>> scanAudio();

  /// Devuelve la ruta de una imagen de portada extraída de forma nativa,
  /// o `null` si la pista no tiene portada embebida.
  Future<String?> loadArtwork({
    required String contentUri,
    required String cacheKey,
  });
}

/// Resuelve la portada de una canción para la interfaz.
abstract interface class ArtworkProvider {
  Future<String?> artworkPath({
    required String contentUri,
    required String cacheKey,
  });
}
