import '../../../core/constants/app_constants.dart';

/// Umbral configurable que define una reproducción válida.
class PlaybackTrackerConfig {
  const PlaybackTrackerConfig({
    this.minListened = const Duration(seconds: AppConstants.minPlayedSeconds),
    this.shortTrackMaxDuration = const Duration(
      seconds: AppConstants.shortTrackMaxSeconds,
    ),
    this.shortTrackFraction = AppConstants.shortTrackFraction,
    this.completedFraction = AppConstants.completedFraction,
  });

  final Duration minListened;
  final Duration shortTrackMaxDuration;
  final double shortTrackFraction;
  final double completedFraction;

  /// Canciones cortas: el 50 % de su duración (nunca más de 30 s).
  /// Canciones normales o de duración desconocida: 30 s.
  Duration thresholdFor(Duration? trackDuration) {
    if (trackDuration == null ||
        trackDuration <= Duration.zero ||
        trackDuration > shortTrackMaxDuration) {
      return minListened;
    }
    final fraction = trackDuration * shortTrackFraction;
    return fraction < minListened ? fraction : minListened;
  }
}

/// Acumula el tiempo realmente escuchado de una pista.
///
/// La reproducción se contabiliza una sola vez por sesión de pista: pausar,
/// reanudar, adelantar la posición o reconstruir la interfaz no la incrementan.
class PlaybackSessionTracker {
  PlaybackSessionTracker({this.config = const PlaybackTrackerConfig()});

  final PlaybackTrackerConfig config;

  int? _songId;
  int _durationMs = 0;
  int _listenedMs = 0;
  bool _counted = false;
  bool _active = false;

  int? get songId => _songId;
  int get listenedMs => _listenedMs;
  int get durationMs => _durationMs;
  bool get isCounted => _counted;
  bool get isActive => _active;

  Duration get threshold =>
      config.thresholdFor(Duration(milliseconds: _durationMs));

  /// Inicia una sesión nueva para [songId]; descarta el estado anterior.
  void startSession({required int songId, required int? durationMs}) {
    _songId = songId;
    _durationMs = durationMs ?? 0;
    _listenedMs = 0;
    _counted = false;
    _active = true;
  }

  /// Suma tiempo escuchado real. Devuelve `true` solo en el instante en que la
  /// sesión alcanza el umbral de reproducción válida.
  bool addListened(int deltaMs) {
    if (!_active || deltaMs <= 0) return false;
    _listenedMs += deltaMs;
    if (!_counted && _listenedMs >= threshold.inMilliseconds) {
      _counted = true;
      return true;
    }
    return false;
  }

  bool get isCompleted {
    if (!_active || _durationMs <= 0) return false;
    return _listenedMs >= _durationMs * config.completedFraction;
  }
}
