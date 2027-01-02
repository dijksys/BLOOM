import 'dart:async';

import 'package:bloom/database/bloom_database.dart';
import 'package:bloom/features/player/data/bloom_audio_handler.dart';
import 'package:bloom/features/player/data/drift_playback_stats_recorder.dart';
import 'package:bloom/features/player/domain/playback_state.dart';
import 'package:bloom/features/settings/data/drift_preferences_repository.dart';
import 'package:bloom/platform/android/widgets/player_widget_publisher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';

import '../helpers/fakes.dart';

class _FakeWidgetPublisher implements PlayerWidgetPublisher {
  _FakeWidgetPublisher({this.fail = false});

  final bool fail;
  final List<PlayerWidgetSnapshot> snapshots = [];
  Completer<void>? gate;

  @override
  Future<void> publish(PlayerWidgetSnapshot snapshot) async {
    if (fail) throw StateError('widget error');
    final pending = gate;
    if (pending != null) await pending.future;
    snapshots.add(snapshot);
  }
}

BloomAudioHandler _handler(BloomDatabase db, PlayerWidgetPublisher publisher) {
  return BloomAudioHandler(
    player: AudioPlayer(),
    preferences: DriftPreferencesRepository(db),
    stats: DriftPlaybackStatsRecorder(db),
    trackLoader: FakeTrackLoader(const []),
    artworkProvider: FakeArtworkProvider(),
    widgetPublisher: publisher,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HomeWidgetPlayerWidgetPublisher', () {
    test(
      'publica todas las claves y evita actualizaciones duplicadas',
      () async {
        final saved = <String, Object>{};
        var updates = 0;
        final publisher = HomeWidgetPlayerWidgetPublisher(
          saveData: (key, value) async {
            saved[key] = value!;
            return true;
          },
          updateWidget: () async {
            updates++;
            return true;
          },
        );
        const snapshot = PlayerWidgetSnapshot(
          hasTrack: true,
          songId: 7,
          title: 'Canción',
          artist: 'Artista',
          isPlaying: true,
          artworkPath: '/tmp/cover.jpg',
          durationMs: 123000,
          technicalInfo: 'MP3 · 320 kbps',
        );

        await publisher.publish(snapshot);
        expect(updates, 1);
        expect(saved, {
          'bloom_has_track': true,
          'bloom_track_id': 7,
          'bloom_track_title': 'Canción',
          'bloom_track_artist': 'Artista',
          'bloom_is_playing': true,
          'bloom_artwork_path': '/tmp/cover.jpg',
          'bloom_duration_ms': 123000,
          'bloom_technical_info': 'MP3 · 320 kbps',
        });

        // Misma firma: no se vuelve a escribir ni actualizar.
        await publisher.publish(snapshot);
        expect(updates, 1);

        // Cambios de pista, portada o play/pausa sí actualizan.
        await publisher.publish(
          const PlayerWidgetSnapshot(
            hasTrack: true,
            songId: 8,
            title: 'Otra',
            artist: 'Otro',
            isPlaying: false,
            artworkPath: '/tmp/other.jpg',
            durationMs: 90000,
            technicalInfo: 'FLAC · 44.1 kHz · 16-bit',
          ),
        );
        expect(updates, 2);
        expect(saved['bloom_track_id'], 8);
        expect(saved['bloom_is_playing'], false);
        expect(saved['bloom_artwork_path'], '/tmp/other.jpg');

        await publisher.publish(PlayerWidgetSnapshot.empty);
        expect(updates, 3);
        expect(saved['bloom_has_track'], false);
        expect(saved['bloom_track_title'], '');
        expect(saved['bloom_artwork_path'], '');
        expect(saved['bloom_technical_info'], '');
      },
    );

    test('la firma excluye la posición/estado no visual', () {
      const a = PlayerWidgetSnapshot(
        hasTrack: true,
        songId: 1,
        title: 'T',
        artist: 'A',
        isPlaying: true,
        durationMs: 1000,
      );
      const b = PlayerWidgetSnapshot(
        hasTrack: true,
        songId: 1,
        title: 'T',
        artist: 'A',
        isPlaying: true,
        durationMs: 2000,
      );
      expect(a.signature, b.signature);
      const c = PlayerWidgetSnapshot(
        hasTrack: true,
        songId: 1,
        title: 'T',
        artist: 'A',
        isPlaying: false,
        durationMs: 1000,
      );
      expect(a.signature, isNot(c.signature));
    });
  });

  group('BloomAudioHandler -> widget publisher', () {
    test('publica estado vacío una sola vez y no en cada emisión', () async {
      final db = memoryDatabase();
      addTearDown(db.close);
      final fake = _FakeWidgetPublisher();
      final handler = _handler(db, fake);
      addTearDown(handler.dispose);

      await handler.setRepeat(PlaybackRepeatMode.off);
      await Future<void>.delayed(Duration.zero);
      expect(fake.snapshots, hasLength(1));
      expect(fake.snapshots.single.hasTrack, isFalse);
      expect(fake.snapshots.single.isPlaying, isFalse);

      await handler.setRepeat(PlaybackRepeatMode.off);
      await Future<void>.delayed(Duration.zero);
      expect(fake.snapshots, hasLength(1));
    });

    test('un error del widget no interrumpe la reproducción', () async {
      final db = memoryDatabase();
      addTearDown(db.close);
      final handler = _handler(db, _FakeWidgetPublisher(fail: true));
      addTearDown(handler.dispose);

      await handler.setShuffle(true);
      expect(handler.state.shuffleEnabled, isTrue);
      expect(
        (await DriftPreferencesRepository(
          db,
        ).loadPlaybackPreferences()).shuffleEnabled,
        isTrue,
      );
    });

    test(
      'cambios no visuales no duplican la actualización del widget',
      () async {
        final db = memoryDatabase();
        addTearDown(db.close);
        final fake = _FakeWidgetPublisher()..gate = Completer<void>();
        final handler = _handler(db, fake);
        addTearDown(handler.dispose);

        await handler.setRepeat(PlaybackRepeatMode.off);
        // Mientras la primera publicación sigue en curso, aleatorio cambia sin
        // alterar la instantánea visual: se descarta la publicación repetida.
        await handler.setShuffle(true);
        await handler.setShuffle(false);
        fake.gate!.complete();
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(fake.snapshots, hasLength(1));
        expect(fake.snapshots.single.isPlaying, isFalse);
        expect(handler.playbackState.value.controls, isNotEmpty);
      },
    );
  });
}
