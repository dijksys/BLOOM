/// Límites y claves compartidas por el dominio y la presentación.
abstract final class AppConstants {
  static const String appName = 'BLOOM';

  /// Límite de playlists fijadas simultáneamente (regla de negocio).
  static const int maxPinnedPlaylists = 2;

  /// Máximo de elementos en "Más escuchadas" de Inicio.
  static const int topPlayedLimit = 6;

  /// Máximo de canciones en "Mis canciones" de Inicio.
  static const int homeSongsLimit = 8;

  /// Reproducción válida: 30 s escuchados o el 50 % de canciones cortas.
  static const int minPlayedSeconds = 30;
  static const double shortTrackFraction = 0.5;
  static const int shortTrackMaxSeconds = 60;

  /// Finalización aproximada de una pista para marcarla como completada.
  static const double completedFraction = 0.95;

  static const int searchDebounceMs = 300;
  static const int searchHistoryLimit = 30;
  static const int searchResultsLimit = 50;

  static const String mediaChannel = 'com.bloom.bloom/media';

  static const String prefRepeatMode = 'playback.repeat_mode';
  static const String prefShuffle = 'playback.shuffle';
  static const String prefLastPlayback = 'playback.last_state';
  static const String prefLibraryLastUpdated = 'library.last_updated_at';
}
