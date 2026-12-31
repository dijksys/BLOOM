import 'package:drift/drift.dart';

import '../../../database/bloom_database.dart';
import '../../../database/daos/playlists_dao.dart';
import '../../music_library/data/song_mapper.dart';
import '../../music_library/domain/song.dart';
import '../domain/playlist.dart';
import '../domain/playlist_repository.dart';

class DriftPlaylistRepository implements PlaylistRepository {
  DriftPlaylistRepository(this._db);

  final BloomDatabase _db;

  @override
  Stream<List<Playlist>> watchPlaylists() {
    final trigger = _db
        .customSelect(
          'SELECT 1',
          readsFrom: {_db.playlists, _db.playlistTracks, _db.songs},
        )
        .watch();
    return trigger.asyncMap((_) => getPlaylists());
  }

  @override
  Future<List<Playlist>> getPlaylists() async {
    final rows = await _db.playlistsDao.getAllPlaylists();
    return hydratePlaylists(rows);
  }

  /// Construye resúmenes (conteo y portada) para las filas indicadas usando
  /// una sola consulta de pistas, sin N+1.
  Future<List<Playlist>> hydratePlaylists(List<PlaylistRow> rows) async {
    if (rows.isEmpty) return const [];
    final ids = rows.map((r) => r.id).toSet();
    final tracks =
        await (_db.select(_db.playlistTracks).join([
                innerJoin(
                  _db.songs,
                  _db.songs.id.equalsExp(_db.playlistTracks.songId),
                ),
              ])
              ..where(_db.playlistTracks.playlistId.isIn(ids))
              ..orderBy([
                OrderingTerm.asc(_db.playlistTracks.playlistId),
                OrderingTerm.asc(_db.playlistTracks.position),
              ]))
            .get();

    final counts = <int, int>{};
    final covers = <int, List<Song>>{};
    for (final row in tracks) {
      final track = row.readTable(_db.playlistTracks);
      final song = row.readTable(_db.songs);
      counts.update(track.playlistId, (value) => value + 1, ifAbsent: () => 1);
      if (song.isAvailable) {
        final list = covers.putIfAbsent(track.playlistId, () => []);
        if (list.length < 4) list.add(songFromRow(song));
      }
    }

    return sortPlaylists([
      for (final row in rows)
        Playlist(
          id: row.id,
          name: row.name,
          createdAt: DateTime.fromMillisecondsSinceEpoch(row.createdAt),
          updatedAt: DateTime.fromMillisecondsSinceEpoch(row.updatedAt),
          isPinned: row.isPinned,
          pinnedPosition: row.pinnedPosition,
          trackCount: counts[row.id] ?? 0,
          coverSongs: covers[row.id] ?? const [],
        ),
    ]);
  }

  @override
  Future<Playlist?> getPlaylist(int id) async {
    final row = await _db.playlistsDao.getPlaylist(id);
    if (row == null) return null;
    final hydrated = await hydratePlaylists([row]);
    return hydrated.first;
  }

  @override
  Stream<List<PlaylistTrackEntry>> watchTracks(int playlistId) {
    return _db.playlistsDao
        .watchPlaylistTracks(playlistId)
        .map(_mapTrackEntries);
  }

  @override
  Future<List<PlaylistTrackEntry>> getTracks(int playlistId) async {
    final rows = await _db.playlistsDao.getPlaylistTracks(playlistId);
    return _mapTrackEntries(rows);
  }

  List<PlaylistTrackEntry> _mapTrackEntries(List<PlaylistTrackWithSong> rows) {
    return rows
        .map(
          (row) => PlaylistTrackEntry(
            song: songFromRow(row.song),
            position: row.track.position,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<int> createPlaylist(String name) async {
    final normalized = normalizePlaylistName(name);
    return _db.playlistsDao.createPlaylist(
      normalized,
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  @override
  Future<void> renamePlaylist(int id, String name) async {
    final normalized = normalizePlaylistName(name);
    return _db.playlistsDao.renamePlaylist(
      id,
      normalized,
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  @override
  Future<void> deletePlaylist(int id) => _db.playlistsDao.deletePlaylist(id);

  @override
  Future<void> pinPlaylist(int id) {
    return _db.playlistsDao.pinPlaylist(
      id,
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  @override
  Future<void> unpinPlaylist(int id) => _db.playlistsDao.unpinPlaylist(id);

  @override
  Future<void> addSongs(int playlistId, List<int> songIds) {
    return _db.playlistsDao.addSongs(
      playlistId,
      songIds,
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  @override
  Future<void> removeSong(int playlistId, int songId) {
    return _db.playlistsDao.removeSong(
      playlistId,
      songId,
      DateTime.now().millisecondsSinceEpoch,
    );
  }
}
