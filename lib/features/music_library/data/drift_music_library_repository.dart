import 'package:drift/drift.dart';

import '../../../database/bloom_database.dart';
import '../domain/music_library_repository.dart';
import '../domain/song.dart';
import 'song_mapper.dart';

class DriftMusicLibraryRepository implements MusicLibraryRepository {
  DriftMusicLibraryRepository(this._db);

  final BloomDatabase _db;

  @override
  Stream<List<Song>> watchAvailableSongs() {
    return _db.songsDao.watchAvailableSongs().map(
      (rows) => rows.map(songFromRow).toList(growable: false),
    );
  }

  @override
  Stream<List<Song>> watchAvailableSongsLimited(int limit) {
    return _db.songsDao
        .watchAvailableSongs(limit: limit)
        .map((rows) => rows.map(songFromRow).toList(growable: false));
  }

  @override
  Future<List<Song>> getAvailableSongs() async {
    final rows = await _db.songsDao.getAvailableSongs();
    return rows.map(songFromRow).toList();
  }

  @override
  Future<List<Song>> getAllSongs() async {
    final rows = await _db.songsDao.getAllSongs();
    return rows.map(songFromRow).toList();
  }

  @override
  Future<Song?> getSongById(int id) async {
    final row = await _db.songsDao.getSongById(id);
    return row == null ? null : songFromRow(row);
  }

  @override
  Future<List<Song>> getSongsByIds(List<int> ids) async {
    final rows = await _db.songsDao.getSongsByIds(ids);
    final byId = {for (final row in rows) row.id: songFromRow(row)};
    return [
      for (final id in ids)
        if (byId[id] != null) byId[id]!,
    ];
  }

  @override
  Stream<int> watchAvailableCount() => _db.songsDao.watchAvailableCount();

  @override
  Future<LibraryScanSummary> applyScan(
    List<ScannedSong> scanned, {
    required DateTime scannedAt,
  }) {
    return _db.transaction(() async {
      final dao = _db.songsDao;
      final existing = await dao.getAllSongs();
      final bySourceId = {for (final row in existing) row.sourceId: row};
      final matched = <int>{};
      final scannedSourceIds = <String>{};

      var added = 0;
      var updated = 0;

      for (final item in scanned) {
        if (!scannedSourceIds.add(item.sourceId)) continue;

        SongRow? current = bySourceId[item.sourceId];
        var relinked = false;
        if (current == null) {
          current = _findRelinkCandidate(existing, matched, item);
          relinked = current != null;
        } else if (matched.contains(current.id)) {
          continue;
        }
        matched.add(current?.id ?? -1);

        if (current == null) {
          await dao.insertSong(
            SongsCompanion.insert(
              sourceId: item.sourceId,
              contentUri: item.contentUri,
              title: item.title,
              artist: item.artist,
              album: Value(item.album),
              albumArtist: Value(item.albumArtist),
              fileName: Value(item.fileName),
              durationMs: Value(item.durationMs),
              mimeType: Value(item.mimeType),
              codec: Value(item.codec),
              bitrateBps: Value(item.bitrateBps),
              sampleRateHz: Value(item.sampleRateHz),
              bitDepth: Value(item.bitDepth),
              channels: Value(item.channels),
              fileSize: Value(item.fileSize),
              modifiedAt: Value(item.modifiedAt),
              albumArtUri: Value(item.albumArtUri),
              isAvailable: const Value(true),
            ),
          );
          added++;
          continue;
        }

        final changed =
            relinked ||
            !current.isAvailable ||
            current.contentUri != item.contentUri ||
            current.title != item.title ||
            current.artist != item.artist ||
            current.album != item.album ||
            current.durationMs != item.durationMs ||
            current.fileSize != item.fileSize ||
            current.modifiedAt != item.modifiedAt;
        await dao.updateSong(
          current.id,
          SongsCompanion(
            sourceId: Value(item.sourceId),
            contentUri: Value(item.contentUri),
            title: Value(item.title),
            artist: Value(item.artist),
            album: Value(item.album),
            albumArtist: Value(item.albumArtist),
            fileName: Value(item.fileName),
            durationMs: Value(item.durationMs),
            mimeType: Value(item.mimeType),
            codec: Value(item.codec),
            bitrateBps: Value(item.bitrateBps),
            sampleRateHz: Value(item.sampleRateHz),
            bitDepth: Value(item.bitDepth),
            channels: Value(item.channels),
            fileSize: Value(item.fileSize),
            modifiedAt: Value(item.modifiedAt),
            albumArtUri: Value(item.albumArtUri),
            isAvailable: const Value(true),
          ),
        );
        if (changed) updated++;
      }

      final missing = existing
          .where(
            (row) =>
                row.isAvailable &&
                !matched.contains(row.id) &&
                !scannedSourceIds.contains(row.sourceId),
          )
          .map((row) => row.id)
          .toList();
      await dao.markUnavailable(missing);

      return LibraryScanSummary(
        totalFound: scannedSourceIds.length,
        added: added,
        updated: updated,
        removed: missing.length,
        scannedAt: scannedAt,
      );
    });
  }

  /// Si MediaStore reasignó el ID, reutiliza la fila no disponible con la
  /// misma huella para conservar estadísticas y pertenencia a playlists.
  SongRow? _findRelinkCandidate(
    List<SongRow> existing,
    Set<int> matched,
    ScannedSong item,
  ) {
    for (final row in existing) {
      if (row.isAvailable || matched.contains(row.id)) continue;
      if (row.title != item.title || row.artist != item.artist) continue;
      if (row.durationMs != item.durationMs) continue;
      if (row.fileSize != item.fileSize) continue;
      return row;
    }
    return null;
  }
}
