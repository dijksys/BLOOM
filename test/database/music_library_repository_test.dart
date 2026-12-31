import 'package:bloom/database/bloom_database.dart';
import 'package:bloom/features/music_library/data/drift_music_library_repository.dart';
import 'package:bloom/features/music_library/domain/song.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

ScannedSong _scanned({
  String sourceId = '1',
  String? title,
  String? artist,
  int? durationMs = 180000,
  int? fileSize = 1000,
  int? modifiedAt = 1000,
  String? mimeType = 'audio/mpeg',
}) {
  return ScannedSong(
    sourceId: sourceId,
    contentUri: 'content://media/external/audio/media/$sourceId',
    title: title ?? 'Canción $sourceId',
    artist: artist ?? 'Artista $sourceId',
    durationMs: durationMs,
    fileSize: fileSize,
    modifiedAt: modifiedAt,
    mimeType: mimeType,
  );
}

void main() {
  late BloomDatabase db;
  late DriftMusicLibraryRepository repo;

  setUp(() {
    db = memoryDatabase();
    repo = DriftMusicLibraryRepository(db);
  });

  tearDown(() => db.close());

  test('ordena alfabéticamente por título y luego por artista', () async {
    await repo.applyScan([
      _scanned(sourceId: '1', title: 'Zeta', artist: 'Ana'),
      _scanned(sourceId: '2', title: 'amor', artist: 'Zoe'),
      _scanned(sourceId: '3', title: 'Amor', artist: 'Ana'),
      _scanned(sourceId: '4', title: 'Bailar', artist: 'Luis'),
    ], scannedAt: DateTime(2026));

    final songs = await repo.getAvailableSongs();
    expect(songs.map((s) => '${s.title}/${s.artist}').toList(), [
      'Amor/Ana',
      'amor/Zoe',
      'Bailar/Luis',
      'Zeta/Ana',
    ]);
  });

  test('watchAvailableSongsLimited respeta el límite de 8', () async {
    await repo.applyScan([
      for (var i = 1; i <= 12; i++) _scanned(sourceId: '$i', title: 'Pista $i'),
    ], scannedAt: DateTime(2026));
    final limited = await repo.watchAvailableSongsLimited(8).first;
    expect(limited, hasLength(8));
    final all = await repo.watchAvailableSongs().first;
    expect(all, hasLength(12));
  });

  test('escaneos repetidos no duplican canciones', () async {
    final scanned = [
      _scanned(sourceId: '1', title: 'Uno'),
      _scanned(sourceId: '2', title: 'Dos'),
    ];
    await repo.applyScan(scanned, scannedAt: DateTime(2026));
    final second = await repo.applyScan(
      scanned,
      scannedAt: DateTime(2026, 1, 2),
    );

    expect(second.added, 0);
    expect(second.updated, 0);
    expect(second.removed, 0);
    expect(second.totalFound, 2);
    expect(await repo.getAllSongs(), hasLength(2));
  });

  test('actualizar metadatos conserva id, estadísticas y playlists', () async {
    await repo.applyScan([
      _scanned(
        sourceId: '1',
        title: 'Original',
        fileSize: 1000,
        modifiedAt: 100,
      ),
    ], scannedAt: DateTime(2026));
    final song = (await repo.getAvailableSongs()).single;

    final sessionId = await db.playbackDao.createSession(
      songId: song.id,
      playlistId: null,
      startedAtMs: 50,
    );
    await db.playbackDao.countValidPlay(
      sessionId: sessionId,
      songId: song.id,
      listenedMs: 30000,
      completed: false,
      playedAtMs: 60,
    );

    final playlistId = await db.playlistsDao.createPlaylist('Favoritas', 10);
    await db.playlistsDao.addSongs(playlistId, [song.id], 11);

    final summary = await repo.applyScan([
      _scanned(
        sourceId: '1',
        title: 'Actualizada',
        fileSize: 2000,
        modifiedAt: 200,
      ),
    ], scannedAt: DateTime(2026, 1, 3));

    final updated = await repo.getSongById(song.id);
    expect(summary.updated, 1);
    expect(updated, isNotNull);
    expect(updated!.title, 'Actualizada');
    expect(updated.playCount, 1);
    expect(updated.lastPlayedAt, 60);
    expect(updated.fileSize, 2000);

    final tracks = await db.playlistsDao.getPlaylistTracks(playlistId);
    expect(tracks.single.song.id, song.id);
  });

  test(
    'archivos eliminados se marcan no disponibles sin borrar datos',
    () async {
      await repo.applyScan([
        _scanned(sourceId: '1'),
        _scanned(sourceId: '2'),
      ], scannedAt: DateTime(2026));
      final songs = await repo.getAllSongs();
      final removedSong = songs.firstWhere((s) => s.sourceId == '2');
      final sessionId = await db.playbackDao.createSession(
        songId: removedSong.id,
        playlistId: null,
        startedAtMs: 1,
      );
      await db.playbackDao.countValidPlay(
        sessionId: sessionId,
        songId: removedSong.id,
        listenedMs: 30000,
        completed: false,
        playedAtMs: 2,
      );

      final summary = await repo.applyScan([
        _scanned(sourceId: '1'),
      ], scannedAt: DateTime(2026, 1, 2));

      expect(summary.removed, 1);
      expect(await repo.getAvailableSongs(), hasLength(1));
      final all = await repo.getAllSongs();
      expect(all, hasLength(2));
      final hidden = all.firstWhere((s) => s.sourceId == '2');
      expect(hidden.isAvailable, isFalse);
      expect(hidden.playCount, 1);
      expect(hidden.lastPlayedAt, 2);
    },
  );

  test('detecta nuevas, modificadas y eliminadas en el resumen', () async {
    await repo.applyScan([
      _scanned(sourceId: '1', modifiedAt: 10),
      _scanned(sourceId: '2', modifiedAt: 10),
    ], scannedAt: DateTime(2026));
    final summary = await repo.applyScan([
      _scanned(sourceId: '1', modifiedAt: 10),
      _scanned(sourceId: '2', modifiedAt: 20),
      _scanned(sourceId: '3', modifiedAt: 10),
    ], scannedAt: DateTime(2026, 1, 2));
    expect(summary.totalFound, 3);
    expect(summary.added, 1);
    expect(summary.updated, 1);
    expect(summary.removed, 0);
  });

  test('revincular por huella conserva identidad cuando cambia el id de MediaStore', () async {
    await repo.applyScan([
      _scanned(
        sourceId: '10',
        title: 'Misma',
        artist: 'Artista',
        durationMs: 123456,
        fileSize: 5555,
      ),
    ], scannedAt: DateTime(2026));
    final original = (await repo.getAvailableSongs()).single;
    final sessionId = await db.playbackDao.createSession(
      songId: original.id,
      playlistId: null,
      startedAtMs: 1,
    );
    await db.playbackDao.countValidPlay(
      sessionId: sessionId,
      songId: original.id,
      listenedMs: 30000,
      completed: false,
      playedAtMs: 2,
    );

    // Desaparece...
    await repo.applyScan(const [], scannedAt: DateTime(2026, 1, 2));
    expect((await repo.getSongById(original.id))!.isAvailable, isFalse);

    // ...y reaparece con otro _ID de MediaStore.
    final summary = await repo.applyScan([
      _scanned(
        sourceId: '99',
        title: 'Misma',
        artist: 'Artista',
        durationMs: 123456,
        fileSize: 5555,
      ),
    ], scannedAt: DateTime(2026, 1, 3));

    expect(summary.added, 0);
    expect(summary.updated, 1);
    final songs = await repo.getAllSongs();
    expect(songs, hasLength(1));
    expect(songs.single.id, original.id);
    expect(songs.single.sourceId, '99');
    expect(songs.single.isAvailable, isTrue);
    expect(songs.single.playCount, 1);
  });

  test('los metadatos técnicos desconocidos permanecen nulos', () async {
    await repo.applyScan([_scanned(sourceId: '1')], scannedAt: DateTime(2026));
    final song = (await repo.getAvailableSongs()).single;
    expect(song.codec, isNull);
    expect(song.bitrateBps, isNull);
    expect(song.sampleRateHz, isNull);
    expect(song.bitDepth, isNull);
    expect(song.channels, isNull);
    expect(song.album, isNull);
  });

  test('watchAvailableCount emite el recuento real', () async {
    expect(await repo.watchAvailableCount().first, 0);
    await repo.applyScan([
      _scanned(sourceId: '1'),
      _scanned(sourceId: '2'),
    ], scannedAt: DateTime(2026));
    expect(await repo.watchAvailableCount().first, 2);
  });

  test(
    'getSongsByIds conserva el orden solicitado y omite inexistentes',
    () async {
      await repo.applyScan([
        _scanned(sourceId: '1', title: 'A'),
        _scanned(sourceId: '2', title: 'B'),
      ], scannedAt: DateTime(2026));
      final all = await repo.getAllSongs();
      final byTitle = {for (final song in all) song.title: song};
      final loaded = await repo.getSongsByIds([
        byTitle['B']!.id,
        9999,
        byTitle['A']!.id,
      ]);
      expect(loaded.map((s) => s.title).toList(), ['B', 'A']);
    },
  );
}
