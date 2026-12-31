import '../../../core/constants/app_constants.dart';
import '../../../database/bloom_database.dart';
import '../../player/domain/playback_state.dart';
import '../domain/preferences_repository.dart';

class DriftPreferencesRepository implements PreferencesRepository {
  DriftPreferencesRepository(this._db);

  final BloomDatabase _db;

  @override
  Future<String?> getValue(String key) => _db.preferencesDao.getValue(key);

  @override
  Future<void> setValue(String key, String value) {
    return _db.preferencesDao.setValue(
      key,
      value,
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  @override
  Future<void> removeValue(String key) => _db.preferencesDao.remove(key);

  @override
  Future<PlaybackPreferences> loadPlaybackPreferences() async {
    final repeatRaw = await getValue(AppConstants.prefRepeatMode);
    final shuffleRaw = await getValue(AppConstants.prefShuffle);
    final repeatMode = PlaybackRepeatMode.values.firstWhere(
      (mode) => mode.name == repeatRaw,
      orElse: () => PlaybackRepeatMode.off,
    );
    return PlaybackPreferences(
      repeatMode: repeatMode,
      shuffleEnabled: shuffleRaw == 'true',
    );
  }

  @override
  Future<void> savePlaybackPreferences(PlaybackPreferences preferences) async {
    await setValue(AppConstants.prefRepeatMode, preferences.repeatMode.name);
    await setValue(
      AppConstants.prefShuffle,
      preferences.shuffleEnabled ? 'true' : 'false',
    );
  }
}
