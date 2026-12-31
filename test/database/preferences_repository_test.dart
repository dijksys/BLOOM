import 'package:bloom/database/bloom_database.dart';
import 'package:bloom/features/player/domain/playback_state.dart';
import 'package:bloom/features/settings/data/drift_preferences_repository.dart';
import 'package:bloom/features/settings/domain/preferences_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

void main() {
  late BloomDatabase db;
  late DriftPreferencesRepository repo;

  setUp(() {
    db = memoryDatabase();
    repo = DriftPreferencesRepository(db);
  });

  tearDown(() => db.close());

  test('valores por defecto de reproducción', () async {
    final prefs = await repo.loadPlaybackPreferences();
    expect(prefs.repeatMode, PlaybackRepeatMode.off);
    expect(prefs.shuffleEnabled, isFalse);
  });

  test('persiste y recupera repetición y aleatorio', () async {
    await repo.savePlaybackPreferences(
      const PlaybackPreferences(
        repeatMode: PlaybackRepeatMode.one,
        shuffleEnabled: true,
      ),
    );

    final reloaded = DriftPreferencesRepository(db);
    final prefs = await reloaded.loadPlaybackPreferences();
    expect(prefs.repeatMode, PlaybackRepeatMode.one);
    expect(prefs.shuffleEnabled, isTrue);
  });

  test('valores corruptos o desconocidos caen a los predeterminados', () async {
    await repo.setValue('playback.repeat_mode', 'modo-inventado');
    await repo.setValue('playback.shuffle', 'quizás');
    final prefs = await repo.loadPlaybackPreferences();
    expect(prefs.repeatMode, PlaybackRepeatMode.off);
    expect(prefs.shuffleEnabled, isFalse);
  });

  test('clave/valor genérico permite añadir preferencias nuevas', () async {
    await repo.setValue('nueva.clave', 'valor');
    expect(await repo.getValue('nueva.clave'), 'valor');
    await repo.setValue('nueva.clave', 'otro');
    expect(await repo.getValue('nueva.clave'), 'otro');
    await repo.removeValue('nueva.clave');
    expect(await repo.getValue('nueva.clave'), isNull);
    expect(await repo.getValue('no.existe'), isNull);
  });
}
