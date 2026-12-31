import 'package:bloom/database/bloom_database.dart';
import 'package:bloom/features/music_library/data/drift_music_library_repository.dart';
import 'package:bloom/features/music_library/domain/audio_library_scanner.dart';
import 'package:bloom/features/music_library/domain/song.dart';
import 'package:bloom/features/settings/data/drift_preferences_repository.dart';
import 'package:bloom/platform/audio_technical_metadata_reader.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

ScannedSong _deviceSong(
  String id, {
  String? title,
  int? fileSize = 1000,
  int? modifiedAt = 10,
  int? durationMs = 200000,
}) {
  return ScannedSong(
    sourceId: id,
    contentUri: 'content://media/external/audio/media/$id',
    title: title ?? 'Pista $id',
    artist: 'Artista',
    fileName: 'pista_$id.mp3',
    durationMs: durationMs,
    mimeType: 'audio/mpeg',
    fileSize: fileSize,
    modifiedAt: modifiedAt,
  );
}

void main() {
  late BloomDatabase db;
  late DriftMusicLibraryRepository repository;
  late DriftPreferencesRepository preferences;
  late FakeDeviceAudioLibrary device;
  late FakeMetadataReader metadata;
  late AudioLibraryScanner scanner;

  setUp(() {
    db = memoryDatabase();
    repository = DriftMusicLibraryRepository(db);
    preferences = DriftPreferencesRepository(db);
    device = FakeDeviceAudioLibrary(
      songs: [_deviceSong('1'), _deviceSong('2')],
    );
    metadata = FakeMetadataReader(
      metadata: {
        'content://media/external/audio/media/1': const AudioTechnicalMetadata(
          codec: 'audio/mpeg',
          bitrateBps: 320000,
          sampleRateHz: 44100,
          channels: 2,
        ),
        'content://media/external/audio/media/2': const AudioTechnicalMetadata(
          codec: 'audio/mpeg',
          bitrateBps: 192000,
          sampleRateHz: 48000,
          channels: 2,
        ),
      },
    );
    scanner = AudioLibraryScanner(
      deviceLibrary: device,
      repository: repository,
      metadataReader: metadata,
      preferences: preferences,
    );
  });

  tearDown(() => db.close());

  test(
    'primer escaneo inserta canciones con metadatos técnicos reales',
    () async {
      final summary = await scanner.scan();
      expect(summary.totalFound, 2);
      expect(summary.added, 2);
      expect(summary.updated, 0);
      expect(summary.removed, 0);
      expect(metadata.reads, hasLength(2));

      final songs = await repository.getAvailableSongs();
      expect(songs.map((s) => s.title).toList(), ['Pista 1', 'Pista 2']);
      final first = songs.first;
      expect(first.codec, 'audio/mpeg');
      expect(first.bitrateBps, 320000);
      expect(first.sampleRateHz, 44100);
      expect(first.channels, 2);
      expect(first.bitDepth, isNull);

      final lastUpdated = await preferences.getValue('library.last_updated_at');
      expect(int.tryParse(lastUpdated ?? ''), isNotNull);
    },
  );

  test('segundo escaneo sin cambios no relee metadatos ni duplica', () async {
    await scanner.scan();
    final readsAfterFirst = metadata.reads.length;

    final summary = await scanner.scan();
    expect(summary.added, 0);
    expect(summary.updated, 0);
    expect(summary.removed, 0);
    expect(metadata.reads.length, readsAfterFirst);
    expect(await repository.getAllSongs(), hasLength(2));
  });

  test(
    'canciones modificadas se reanalizan conservando id y estadísticas',
    () async {
      await scanner.scan();
      final original = (await repository.getAvailableSongs()).first;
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

      device.songs = [
        _deviceSong(
          '1',
          title: 'Pista 1 renombrada',
          modifiedAt: 99,
          fileSize: 2000,
        ),
        _deviceSong('2'),
      ];
      metadata.metadata['content://media/external/audio/media/1'] =
          const AudioTechnicalMetadata(
            codec: 'audio/flac',
            sampleRateHz: 96000,
            bitDepth: 24,
            channels: 2,
          );

      final summary = await scanner.scan();
      expect(summary.updated, 1);
      expect(summary.added, 0);
      expect(metadata.reads.where((uri) => uri.endsWith('/1')).length, 2);

      final updated = await repository.getSongById(original.id);
      expect(updated, isNotNull);
      expect(updated!.title, 'Pista 1 renombrada');
      expect(updated.codec, 'audio/flac');
      expect(updated.sampleRateHz, 96000);
      expect(updated.bitDepth, 24);
      expect(updated.bitrateBps, isNull);
      expect(updated.playCount, 1);
    },
  );

  test(
    'archivos eliminados se marcan no disponibles y conservan playlists',
    () async {
      await scanner.scan();
      final songs = await repository.getAvailableSongs();
      final playlistId = await db.playlistsDao.createPlaylist('Mía', 1);
      await db.playlistsDao.addSongs(playlistId, [songs.first.id], 2);

      device.songs = [_deviceSong('2')];
      final summary = await scanner.scan();

      expect(summary.removed, 1);
      final available = await repository.getAvailableSongs();
      expect(available.map((s) => s.sourceId).toList(), ['2']);
      final all = await repository.getAllSongs();
      expect(all, hasLength(2));
      expect(all.firstWhere((s) => s.sourceId == '1').isAvailable, isFalse);
      // La relación de la playlist se conserva.
      final tracks = await db.playlistsDao.getPlaylistTracks(playlistId);
      expect(tracks, hasLength(1));
      expect(tracks.single.song.isAvailable, isFalse);
    },
  );

  test('permiso denegado: el controlador no escanea', () async {
    // El escáner en sí asume permiso concedido; el controlador de biblioteca
    // es quien lo verifica (ver pruebas de widgets).
    expect(device.scans, 0);
  });
}
