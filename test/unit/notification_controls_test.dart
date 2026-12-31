import 'package:audio_service/audio_service.dart';
import 'package:bloom/database/bloom_database.dart';
import 'package:bloom/features/player/data/bloom_audio_handler.dart';
import 'package:bloom/features/player/data/drift_playback_stats_recorder.dart';
import 'package:bloom/features/player/data/notification_controls.dart';
import 'package:bloom/features/player/domain/playback_state.dart';
import 'package:bloom/features/settings/data/drift_preferences_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';

import '../helpers/fakes.dart';

/// Crea el handler real con un AudioPlayer sin cola cargada. Las acciones de
/// notificación (aleatorio/repetición) no necesitan reproducción activa.
BloomAudioHandler _handler(BloomDatabase db, {int? androidSdkInt = 35}) {
  return BloomAudioHandler(
    player: AudioPlayer(),
    preferences: DriftPreferencesRepository(db),
    stats: DriftPlaybackStatsRecorder(db),
    trackLoader: FakeTrackLoader(const []),
    artworkProvider: FakeArtworkProvider(),
    androidSdkInt: androidSdkInt,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BloomNotificationControls.build', () {
    test('publica cinco controles en orden con nombres e iconos estables', () {
      final controls = BloomNotificationControls.build(
        playing: false,
        shuffleEnabled: false,
        repeatMode: PlaybackRepeatMode.off,
      );

      expect(controls, hasLength(5));
      expect(controls[0].action, MediaAction.skipToPrevious);
      expect(controls[0].customAction, isNull);
      expect(controls[1].action, MediaAction.custom);
      expect(controls[1].customAction?.name, 'bloom.toggleShuffle');
      expect(controls[1].androidIcon, 'drawable/ic_bloom_shuffle');
      expect(controls[1].label, 'Aleatorio desactivado');
      expect(controls[2].action, MediaAction.play);
      expect(controls[3].action, MediaAction.custom);
      expect(controls[3].customAction?.name, 'bloom.cycleRepeat');
      expect(controls[3].androidIcon, 'drawable/ic_bloom_repeat');
      expect(controls[3].label, 'Repetición desactivada');
      expect(controls[4].action, MediaAction.skipToNext);
      expect(BloomNotificationControls.compactActionIndices, [0, 2, 4]);
    });

    test('los iconos y etiquetas reflejan el estado real', () {
      final active = BloomNotificationControls.build(
        playing: true,
        shuffleEnabled: true,
        repeatMode: PlaybackRepeatMode.all,
      );
      expect(active[1].androidIcon, 'drawable/ic_bloom_shuffle_on');
      expect(active[1].label, 'Aleatorio activado');
      expect(active[2].action, MediaAction.pause);
      expect(active[3].androidIcon, 'drawable/ic_bloom_repeat_on');
      expect(active[3].label, 'Repetir toda la cola');

      final one = BloomNotificationControls.build(
        playing: true,
        shuffleEnabled: false,
        repeatMode: PlaybackRepeatMode.one,
      );
      expect(one[3].androidIcon, 'drawable/ic_bloom_repeat_one');
      expect(one[3].label, 'Repetir una canción');
      expect(one[3].customAction?.name, 'bloom.cycleRepeat');
    });

    test('vista compacta: [0, 2, 4] en Android 13+ y fallback en versiones previas', () {
      expect(BloomNotificationControls.compactIndicesForSdk(null), [0, 2, 4]);
      expect(BloomNotificationControls.compactIndicesForSdk(35), [0, 2, 4]);
      expect(BloomNotificationControls.compactIndicesForSdk(33), [0, 2, 4]);
      expect(BloomNotificationControls.compactIndicesForSdk(32), [0, 1, 2]);
      expect(BloomNotificationControls.compactIndicesForSdk(24), [0, 1, 2]);
    });

    test(
      'dispatchAction enruta aleatorio, repetición y acciones desconocidas',
      () async {
        final calls = <String>[];
        Future<dynamic> dispatch(String name) {
          return BloomNotificationControls.dispatchAction(
            name,
            toggleShuffle: () async => calls.add('shuffle'),
            cycleRepeat: () async => calls.add('repeat'),
            fallback: () async {
              calls.add('fallback');
              return 'base';
            },
          );
        }

        expect(await dispatch('bloom.toggleShuffle'), isNull);
        expect(await dispatch('bloom.cycleRepeat'), isNull);
        expect(await dispatch('otra.accion'), 'base');
        expect(calls, ['shuffle', 'repeat', 'fallback']);
      },
    );
  });

  group('BloomAudioHandler.customAction', () {
    test('aleatorio: alterna estado, persiste, emite a Flutter y actualiza la notificación', () async {
      final db = memoryDatabase();
      addTearDown(db.close);
      final prefs = DriftPreferencesRepository(db);
      final handler = _handler(db);
      // Publica el estado inicial con los controles.
      await handler.setRepeat(PlaybackRepeatMode.off);

      expect(handler.state.shuffleEnabled, isFalse);
      var published = handler.playbackState.value;
      expect(published.controls, hasLength(5));
      expect(published.androidCompactActionIndices, [0, 2, 4]);
      expect(published.controls[1].androidIcon, 'drawable/ic_bloom_shuffle');
      expect(published.controls[1].label, 'Aleatorio desactivado');
      expect(published.shuffleMode, AudioServiceShuffleMode.none);

      // Activar desde la notificación.
      final enabled = handler.stateStream.firstWhere((s) => s.shuffleEnabled);
      expect(await handler.customAction('bloom.toggleShuffle'), isNull);
      expect(await enabled.timeout(const Duration(seconds: 2)), isNotNull);
      expect(handler.state.shuffleEnabled, isTrue);
      expect((await prefs.loadPlaybackPreferences()).shuffleEnabled, isTrue);
      published = handler.playbackState.value;
      expect(published.shuffleMode, AudioServiceShuffleMode.all);
      expect(published.controls[1].customAction?.name, 'bloom.toggleShuffle');
      expect(published.controls[1].androidIcon, 'drawable/ic_bloom_shuffle_on');
      expect(published.controls[1].label, 'Aleatorio activado');

      // Desactivar de nuevo.
      final disabled = handler.stateStream.firstWhere((s) => !s.shuffleEnabled);
      await handler.customAction('bloom.toggleShuffle');
      await disabled.timeout(const Duration(seconds: 2));
      expect(handler.state.shuffleEnabled, isFalse);
      expect((await prefs.loadPlaybackPreferences()).shuffleEnabled, isFalse);
      published = handler.playbackState.value;
      expect(published.shuffleMode, AudioServiceShuffleMode.none);
      expect(published.controls[1].androidIcon, 'drawable/ic_bloom_shuffle');
      expect(published.controls[1].label, 'Aleatorio desactivado');
    });

    test('repetición: ciclo desactivada → toda la cola → una canción → desactivada', () async {
      final db = memoryDatabase();
      addTearDown(db.close);
      final prefs = DriftPreferencesRepository(db);
      final handler = _handler(db);
      await handler.setRepeat(PlaybackRepeatMode.off);

      var published = handler.playbackState.value;
      expect(published.controls[3].androidIcon, 'drawable/ic_bloom_repeat');
      expect(published.controls[3].label, 'Repetición desactivada');
      expect(published.controls[3].customAction?.name, 'bloom.cycleRepeat');
      expect(published.repeatMode, AudioServiceRepeatMode.none);

      // Desactivada → toda la cola.
      final toAll = handler.stateStream.firstWhere(
        (s) => s.repeatMode == PlaybackRepeatMode.all,
      );
      await handler.customAction('bloom.cycleRepeat');
      await toAll.timeout(const Duration(seconds: 2));
      expect(
        (await prefs.loadPlaybackPreferences()).repeatMode,
        PlaybackRepeatMode.all,
      );
      published = handler.playbackState.value;
      expect(published.repeatMode, AudioServiceRepeatMode.all);
      expect(published.controls[3].androidIcon, 'drawable/ic_bloom_repeat_on');
      expect(published.controls[3].label, 'Repetir toda la cola');

      // Toda la cola → una canción.
      final toOne = handler.stateStream.firstWhere(
        (s) => s.repeatMode == PlaybackRepeatMode.one,
      );
      await handler.customAction('bloom.cycleRepeat');
      await toOne.timeout(const Duration(seconds: 2));
      expect(
        (await prefs.loadPlaybackPreferences()).repeatMode,
        PlaybackRepeatMode.one,
      );
      published = handler.playbackState.value;
      expect(published.repeatMode, AudioServiceRepeatMode.one);
      expect(published.controls[3].androidIcon, 'drawable/ic_bloom_repeat_one');
      expect(published.controls[3].label, 'Repetir una canción');

      // Una canción → desactivada.
      final toOff = handler.stateStream.firstWhere(
        (s) => s.repeatMode == PlaybackRepeatMode.off,
      );
      await handler.customAction('bloom.cycleRepeat');
      await toOff.timeout(const Duration(seconds: 2));
      expect(
        (await prefs.loadPlaybackPreferences()).repeatMode,
        PlaybackRepeatMode.off,
      );
      published = handler.playbackState.value;
      expect(published.repeatMode, AudioServiceRepeatMode.none);
      expect(published.controls[3].androidIcon, 'drawable/ic_bloom_repeat');
      expect(published.controls[3].label, 'Repetición desactivada');
    });

    test(
      'una acción desconocida se delega en la clase base sin cambiar el estado',
      () async {
        final db = memoryDatabase();
        addTearDown(db.close);
        final handler = _handler(db);
        await handler.setRepeat(PlaybackRepeatMode.off);

        expect(await handler.customAction('accion.desconocida'), isNull);
        expect(handler.state.repeatMode, PlaybackRepeatMode.off);
        expect(handler.state.shuffleEnabled, isFalse);
      },
    );

    test('en Android < 13 usa índices compactos compatibles con los controles nativos', () async {
      final db = memoryDatabase();
      addTearDown(db.close);
      final handler = _handler(db, androidSdkInt: 31);
      await handler.setRepeat(PlaybackRepeatMode.off);

      final published = handler.playbackState.value;
      expect(published.controls, hasLength(5));
      expect(published.androidCompactActionIndices, [0, 1, 2]);
    });
  });
}
