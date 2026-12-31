import '../../player/domain/playback_state.dart';

class PlaybackPreferences {
  const PlaybackPreferences({
    this.repeatMode = PlaybackRepeatMode.off,
    this.shuffleEnabled = false,
  });

  final PlaybackRepeatMode repeatMode;
  final bool shuffleEnabled;

  PlaybackPreferences copyWith({
    PlaybackRepeatMode? repeatMode,
    bool? shuffleEnabled,
  }) {
    return PlaybackPreferences(
      repeatMode: repeatMode ?? this.repeatMode,
      shuffleEnabled: shuffleEnabled ?? this.shuffleEnabled,
    );
  }
}

/// Preferencias persistidas en la tabla `app_preferences` (clave/valor).
abstract interface class PreferencesRepository {
  Future<String?> getValue(String key);

  Future<void> setValue(String key, String value);

  Future<void> removeValue(String key);

  Future<PlaybackPreferences> loadPlaybackPreferences();

  Future<void> savePlaybackPreferences(PlaybackPreferences preferences);
}
