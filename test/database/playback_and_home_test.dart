import 'package:bloom/database/bloom_database.dart';
import 'package:bloom/features/home/data/drift_home_repository.dart';
import 'package:bloom/features/home/domain/home_repository.dart';
import 'package:bloom/features/playlists/data/drift_playlist_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

void main() {
  late BloomDatabase db;
  late DriftPlaylistRepository playlists;
  late DriftHomeRepository home;

  setUp(() {
    db = memoryDatabase();
    playlists = DriftPlaylistRepository(db);
    home = DriftHomeRepository(db, playlists);
  });

  tearDown(() => db.close());

  Future<int> play({
    required int songId,
    int? playlistId,
    int playedAtMs = 1000,
    int listenedMs = 30000,
    bool completed = false,
  }) async {
    final sessionId = await db.playbackDao.createSession(
      songId: songId,
      playlistId: playlistId,
      startedAtMs: playedAtMs - 1000,
    );
    await db.playbackDao.countValidPlay(
      sessionId: sessionId,
      songId: songId,
      listenedMs: listenedMs,
      completed: completed,
      playedAtMs: playedAtMs,
    );
    return sessionId;
  }

  group('PlaybackDao', () {
    test(
      'una reproducción válida incrementa el contador una sola vez',
      () async {
        final songId = await insertTestSong(db, sourceId: '1');
        final sessionId = await db.playbackDao.createSession(
          songId: songId,
          playlistId: null,
          startedAtMs: 500,
        );

        final first = await db.playbackDao.countValidPlay(
          sessionId: sessionId,
          songId: songId,
          listenedMs: 30000,
          completed: false,
          playedAtMs: 1000,
        );
        final second = await db.playbackDao.countValidPlay(
          sessionId: sessionId,
          songId: songId,
          listenedMs: 60000,
          completed: true,
          playedAtMs: 2000,
        );

        expect(first, isTrue);
        expect(second, isFalse);
        final song = await db.songsDao.getSongById(songId);
        expect(song!.playCount, 1);
        expect(song.lastPlayedAt, 1000);
        final session = await db.playbackDao.getSession(sessionId);
        expect(session!.countedAsPlay, isTrue);
        expect(session.listenedMs, 30000);
        expect(session.completed, isFalse);
      },
    );

    test('sesiones no válidas quedan en el historial sin contar', () async {
      final songId = await insertTestSong(db, sourceId: '1');
      final sessionId = await db.playbackDao.createSession(
        songId: songId,
        playlistId: null,
        startedAtMs: 1,
      );
      await db.playbackDao.updateSession(
        sessionId,
        listenedMs: 4000,
        completed: false,
      );

      final song = await db.songsDao.getSongById(songId);
      expect(song!.playCount, 0);
      expect(song.lastPlayedAt, isNull);
      final history = await db.playbackDao.getSessionsForSong(songId);
      expect(history, hasLength(1));
      expect(history.single.countedAsPlay, isFalse);
      expect(history.single.listenedMs, 4000);
    });

    test('completar una sesión conserva el estado completed', () async {
      final songId = await insertTestSong(db, sourceId: '1');
      final sessionId = await db.playbackDao.createSession(
        songId: songId,
        playlistId: null,
        startedAtMs: 1,
      );
      await db.playbackDao.updateSession(
        sessionId,
        listenedMs: 5000,
        completed: true,
      );
      await db.playbackDao.countValidPlay(
        sessionId: sessionId,
        songId: songId,
        listenedMs: 30000,
        completed: false,
        playedAtMs: 100,
      );
      final session = await db.playbackDao.getSession(sessionId);
      expect(session!.completed, isTrue);
    });
  });

  group('HomeRepository', () {
    test(
      'watchOverview devuelve recuentos reales de canciones y playlists',
      () async {
        await insertTestSong(db, sourceId: '1');
        await insertTestSong(db, sourceId: '2');
        await insertTestSong(db, sourceId: '3', isAvailable: false);
        await playlists.createPlaylist('Una');
        await db.preferencesDao.setValue(
          'library.last_updated_at',
          '123456',
          1,
        );

        final overview = await home.watchOverview().first;
        expect(overview.songCount, 2);
        expect(overview.playlistCount, 1);
        expect(overview.lastUpdatedAt, 123456);
      },
    );

    test(
      'más escuchadas combina canciones y playlists con datos reales',
      () async {
        final alfa = await insertTestSong(db, sourceId: '1', title: 'Alfa');
        final beta = await insertTestSong(db, sourceId: '2', title: 'Beta');
        final gamma = await insertTestSong(db, sourceId: '3', title: 'Gamma');
        final p1 = await playlists.createPlaylist('Playlist uno');
        final p2 = await playlists.createPlaylist('Playlist dos');
        await playlists.addSongs(p1, [beta]);
        await playlists.addSongs(p2, [alfa]);

        await play(songId: alfa, playedAtMs: 100); // Alfa 1
        await play(
          songId: beta,
          playlistId: p1,
          playedAtMs: 200,
        ); // Beta 1, P1 1
        await play(
          songId: beta,
          playlistId: p1,
          playedAtMs: 300,
        ); // Beta 2, P1 2
        await play(
          songId: beta,
          playlistId: p1,
          playedAtMs: 400,
        ); // Beta 3, P1 3
        await play(
          songId: alfa,
          playlistId: p2,
          playedAtMs: 500,
        ); // Alfa 2, P2 1
        await play(
          songId: alfa,
          playlistId: p2,
          playedAtMs: 600,
        ); // Alfa 3, P2 2
        await play(songId: gamma, playedAtMs: 700);
        await play(
          songId: gamma,
          playlistId: p1,
          playedAtMs: 800,
        ); // Gamma 2, P1 4
        await play(
          songId: gamma,
          playlistId: p1,
          playedAtMs: 900,
        ); // Gamma 3, P1 5
        // Sesión no válida: no debe afectar a la popularidad.
        final invalid = await db.playbackDao.createSession(
          songId: gamma,
          playlistId: p2,
          startedAtMs: 800,
        );
        await db.playbackDao.updateSession(
          invalid,
          listenedMs: 3000,
          completed: false,
        );

        final top = await home.watchTopPlayed(limit: 6).first;
        expect(top.map((item) => '${item.title}:${item.playCount}').toList(), [
          'Playlist uno:5',
          'Gamma:3',
          'Alfa:3',
          'Beta:3',
          'Playlist dos:2',
        ]);
        expect(top.first, isA<TopPlaylistItem>());
        expect(top[1], isA<TopSongItem>());

        final limited = await home.watchTopPlayed(limit: 2).first;
        expect(limited.map((item) => item.title).toList(), [
          'Playlist uno',
          'Gamma',
        ]);
      },
    );

    test(
      'las canciones no disponibles no aparecen en más escuchadas',
      () async {
        final songId = await insertTestSong(db, sourceId: '1', title: 'Oculta');
        await play(songId: songId, playedAtMs: 10);
        await (db.update(db.songs)..where((s) => s.id.equals(songId))).write(
          const SongsCompanion(isAvailable: Value(false)),
        );

        final top = await home.watchTopPlayed().first;
        expect(top, isEmpty);
      },
    );

    test('watchTopPlayed es reactivo a nuevas reproducciones', () async {
      final songId = await insertTestSong(db, sourceId: '1', title: 'Reactiva');
      final first = await home.watchTopPlayed().first;
      expect(first, isEmpty);

      await play(songId: songId, playedAtMs: 10);
      final second = await home.watchTopPlayed().first;
      expect(second.single.title, 'Reactiva');
    });
  });
}
