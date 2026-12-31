import 'dart:io';

import 'package:bloom/core/errors/app_exceptions.dart';
import 'package:bloom/database/bloom_database.dart';
import 'package:bloom/features/playlists/data/drift_playlist_repository.dart';
import 'package:bloom/features/playlists/domain/playlist.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

void main() {
  late BloomDatabase db;
  late DriftPlaylistRepository repo;
  late int songA;
  late int songB;
  late int songC;

  setUp(() async {
    db = memoryDatabase();
    repo = DriftPlaylistRepository(db);
    songA = await insertTestSong(db, sourceId: '1', title: 'Alpha');
    songB = await insertTestSong(db, sourceId: '2', title: 'Beta');
    songC = await insertTestSong(db, sourceId: '3', title: 'Gamma');
  });

  tearDown(() => db.close());

  test('crear playlist normaliza el nombre y persiste fechas', () async {
    final id = await repo.createPlaylist('  Viaje  ');
    final playlist = await repo.getPlaylist(id);
    expect(playlist, isNotNull);
    expect(playlist!.name, 'Viaje');
    expect(playlist.isPinned, isFalse);
    expect(playlist.trackCount, 0);
    expect(playlist.createdAt.millisecondsSinceEpoch, greaterThan(0));
  });

  test(
    'crear o renombrar con nombre vacío lanza excepción de dominio',
    () async {
      await expectLater(
        repo.createPlaylist('   '),
        throwsA(isA<InvalidPlaylistNameException>()),
      );
      final id = await repo.createPlaylist('Válida');
      await expectLater(
        repo.renamePlaylist(id, ''),
        throwsA(isA<InvalidPlaylistNameException>()),
      );
    },
  );

  test('renombrar actualiza el nombre', () async {
    final id = await repo.createPlaylist('Antes');
    await repo.renamePlaylist(id, 'Después');
    expect((await repo.getPlaylist(id))!.name, 'Después');
  });

  test('añadir canciones conserva el orden y evita duplicados', () async {
    final id = await repo.createPlaylist('Orden');
    await repo.addSongs(id, [songC, songA, songB]);
    await repo.addSongs(id, [songA]);

    final tracks = await repo.getTracks(id);
    expect(tracks.map((t) => t.song.id).toList(), [songC, songA, songB]);
    expect(tracks.map((t) => t.song.title).toList(), [
      'Gamma',
      'Alpha',
      'Beta',
    ]);
    expect(tracks.map((t) => t.position).toList(), [0, 1, 2]);
    expect((await repo.getPlaylist(id))!.trackCount, 3);
  });

  test('quitar canciones mantiene el orden y renumera posiciones', () async {
    final id = await repo.createPlaylist('Quitar');
    await repo.addSongs(id, [songA, songB, songC]);
    await repo.removeSong(id, songB);

    final tracks = await repo.getTracks(id);
    expect(tracks.map((t) => t.song.id).toList(), [songA, songC]);
    expect(tracks.map((t) => t.position).toList(), [0, 1]);
    expect((await repo.getPlaylist(id))!.trackCount, 2);
    // La canción sigue existiendo en la biblioteca.
    expect(await db.songsDao.getSongById(songB), isNotNull);
  });

  test('eliminar playlist borra solo la playlist y sus relaciones', () async {
    final id = await repo.createPlaylist('Temporal');
    await repo.addSongs(id, [songA, songB]);
    final sessionId = await db.playbackDao.createSession(
      songId: songA,
      playlistId: id,
      startedAtMs: 5,
    );
    await db.playbackDao.countValidPlay(
      sessionId: sessionId,
      songId: songA,
      listenedMs: 30000,
      completed: false,
      playedAtMs: 6,
    );

    await repo.deletePlaylist(id);

    expect(await repo.getPlaylist(id), isNull);
    expect(await repo.getPlaylists(), isEmpty);
    expect((await db.playlistsDao.getPlaylistTracks(id)), isEmpty);
    expect(await db.songsDao.getSongById(songA), isNotNull);
    expect(await db.songsDao.getSongById(songB), isNotNull);
    final session = await db.playbackDao.getSession(sessionId);
    expect(session, isNotNull);
    expect(session!.playlistId, isNull);
    expect(session.countedAsPlay, isTrue);
    // El contador de la canción no se pierde.
    expect((await db.songsDao.getSongById(songA))!.playCount, 1);
  });

  test(
    'fijar dos playlists funciona y la tercera se rechaza sin desfijar',
    () async {
      final p1 = await repo.createPlaylist('Uno');
      final p2 = await repo.createPlaylist('Dos');
      final p3 = await repo.createPlaylist('Tres');

      await repo.pinPlaylist(p1);
      await repo.pinPlaylist(p2);

      await expectLater(
        repo.pinPlaylist(p3),
        throwsA(isA<PinLimitReachedException>()),
      );

      final playlists = await repo.getPlaylists();
      expect(playlists.where((p) => p.isPinned).map((p) => p.id).toSet(), {
        p1,
        p2,
      });
      expect(playlists.take(2).map((p) => p.id).toSet(), {p1, p2});
      expect(playlists.last.id, p3);
      expect(playlists.last.isPinned, isFalse);

      // Tras liberar un espacio se puede fijar la tercera y ocupa el hueco.
      await repo.unpinPlaylist(p1);
      await repo.pinPlaylist(p3);
      final after = await repo.getPlaylists();
      final pinned = after.where((p) => p.isPinned).toList();
      expect(pinned.map((p) => p.id).toSet(), {p2, p3});
      expect(pinned.map((p) => p.pinnedPosition).toSet(), {0, 1});
    },
  );

  test('fijar una playlist ya fijada es idempotente', () async {
    final p1 = await repo.createPlaylist('Uno');
    await repo.pinPlaylist(p1);
    await repo.pinPlaylist(p1);
    final playlist = await repo.getPlaylist(p1);
    expect(playlist!.isPinned, isTrue);
    expect(playlist.pinnedPosition, 0);
  });

  test('watchPlaylists emite cambios en tiempo real', () async {
    final emissions = <List<Playlist>>[];
    final subscription = repo.watchPlaylists().listen(emissions.add);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final id = await repo.createPlaylist('Stream');
    await repo.addSongs(id, [songA]);
    await Future<void>.delayed(const Duration(milliseconds: 80));
    await subscription.cancel();

    expect(emissions, isNotEmpty);
    final last = emissions.last;
    expect(last.single.name, 'Stream');
    expect(last.single.trackCount, 1);
    expect(last.single.coverSongs.single.id, songA);
  });

  test(
    'claves foráneas: pista de playlist con canción inexistente falla',
    () async {
      final id = await repo.createPlaylist('FK');
      await expectLater(
        db
            .into(db.playlistTracks)
            .insert(
              PlaylistTracksCompanion.insert(
                playlistId: id,
                songId: 99999,
                position: 0,
                addedAt: 1,
              ),
            ),
        throwsA(anything),
      );
    },
  );

  test(
    'borrar una canción elimina sus relaciones de playlist (cascade)',
    () async {
      final id = await repo.createPlaylist('Cascade');
      await repo.addSongs(id, [songA, songB]);
      await (db.delete(db.songs)..where((s) => s.id.equals(songA))).go();
      final tracks = await repo.getTracks(id);
      expect(tracks.map((t) => t.song.id).toList(), [songB]);
    },
  );

  test('persistencia tras cerrar y reabrir la conexión', () async {
    final dir = Directory.systemTemp.createTempSync('bloom_db_test');
    final file = File('${dir.path}/bloom.sqlite');
    BloomDatabase open() => BloomDatabase(NativeDatabase(file));

    var fileDb = open();
    final fileRepo = DriftPlaylistRepository(fileDb);
    final songId = await insertTestSong(fileDb, sourceId: 'persist-1');
    final playlistId = await fileRepo.createPlaylist('Persistente');
    await fileRepo.addSongs(playlistId, [songId]);
    await fileRepo.pinPlaylist(playlistId);
    await fileDb.preferencesDao.setValue('playback.repeat_mode', 'one', 123);
    await fileDb.close();

    fileDb = open();
    final reopenedRepo = DriftPlaylistRepository(fileDb);
    final playlist = await reopenedRepo.getPlaylist(playlistId);
    expect(playlist, isNotNull);
    expect(playlist!.name, 'Persistente');
    expect(playlist.isPinned, isTrue);
    expect(playlist.trackCount, 1);
    final tracks = await reopenedRepo.getTracks(playlistId);
    expect(tracks.single.song.id, songId);
    expect(await fileDb.preferencesDao.getValue('playback.repeat_mode'), 'one');

    // La restricción de dos fijadas sigue activa tras reabrir.
    final p2 = await reopenedRepo.createPlaylist('Segunda');
    final p3 = await reopenedRepo.createPlaylist('Tercera');
    await reopenedRepo.pinPlaylist(p2);
    await expectLater(
      reopenedRepo.pinPlaylist(p3),
      throwsA(isA<PinLimitReachedException>()),
    );
    await fileDb.close();
    dir.deleteSync(recursive: true);
  });

  test('updatedAt cambia al modificar el contenido', () async {
    final id = await repo.createPlaylist('Fechas');
    await db.playlistsDao.renamePlaylist(id, 'Fechas 2', 42);
    final row = await db.playlistsDao.getPlaylist(id);
    expect(row!.updatedAt, 42);
    expect(row.name, 'Fechas 2');
    await db.playlistsDao.addSongs(id, [songA], 77);
    expect((await db.playlistsDao.getPlaylist(id))!.updatedAt, 77);
    await db.playlistsDao.removeSong(id, songA, 88);
    expect((await db.playlistsDao.getPlaylist(id))!.updatedAt, 88);
  });

  test('hydratePlaylists no usa la posición como identidad', () async {
    final id = await repo.createPlaylist('Portada');
    await repo.addSongs(id, [songA, songB, songC]);
    // Marca una canción como no disponible: la portada solo usa disponibles.
    await (db.update(db.songs)..where((s) => s.id.equals(songA))).write(
      const SongsCompanion(isAvailable: Value(false)),
    );
    final playlist = (await repo.getPlaylist(id))!;
    expect(playlist.coverSongs.map((s) => s.id).toList(), [songB, songC]);
    expect(playlist.trackCount, 3);
  });
}
