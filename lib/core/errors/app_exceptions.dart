/// Se lanza cuando se intenta fijar una tercera playlist.
class PinLimitReachedException implements Exception {
  const PinLimitReachedException(this.maxPinned);

  final int maxPinned;

  @override
  String toString() =>
      'Solo puedes fijar $maxPinned playlists. Desfija una antes de fijar otra.';
}

/// Se lanza cuando se intenta reproducir una canción no disponible.
class SongUnavailableException implements Exception {
  const SongUnavailableException(this.songId);

  final int songId;

  @override
  String toString() =>
      'La canción $songId no está disponible en el dispositivo.';
}

/// El nombre de una playlist no puede estar vacío.
class InvalidPlaylistNameException implements Exception {
  const InvalidPlaylistNameException();

  @override
  String toString() => 'El nombre de la playlist no puede estar vacío.';
}

/// Error al acceder a la biblioteca del dispositivo.
class AudioLibraryException implements Exception {
  const AudioLibraryException(this.message);

  final String message;

  @override
  String toString() => message;
}
