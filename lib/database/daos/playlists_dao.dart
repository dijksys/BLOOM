import 'package:collection/collection.dart';
import 'package:drift/drift.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exceptions.dart';
import '../bloom_database.dart';
import '../tables/tables.dart';

part 'playlists_dao.g.dart';

/// Fila combinada de una pista dentro de una playlist.
class PlaylistTrackWithSong {
  const PlaylistTrackWithSong(this.track, this.song);

  final PlaylistTrackRow track;
  final SongRow song;
}

@DriftAccessor(tables: [Playlists, PlaylistTracks, Songs])
class PlaylistsDao extends DatabaseAccessor<BloomDatabase>
    with _$PlaylistsDaoMixin {
  PlaylistsDao(super.db);

  Stream<List<PlaylistRow>> watchPlaylists() => select(playlists).watch();

  Future<List<PlaylistRow>> getAllPlaylists() => select(playlists).get();

  Future<PlaylistRow?> getPlaylist(int id) {
    return (select(playlists)..where((p) => p.id.equals(id))).getSingleOrNull();
  }

  Stream<List<PlaylistTrackWithSong>> watchPlaylistTracks(int playlistId) {
    final query =
        select(playlistTracks)
            .join([innerJoin(songs, songs.id.equalsExp(playlistTracks.songId))])
          ..where(playlistTracks.playlistId.equals(playlistId))
          ..orderBy([OrderingTerm.asc(playlistTracks.position)]);
    return query.watch().map(
      (rows) => rows
          .map(
            (row) => PlaylistTrackWithSong(
              row.readTable(playlistTracks),
              row.readTable(songs),
            ),
          )
          .toList(),
    );
  }

  Future<List<PlaylistTrackWithSong>> getPlaylistTracks(int playlistId) async {
    final query =
        select(playlistTracks)
            .join([innerJoin(songs, songs.id.equalsExp(playlistTracks.songId))])
          ..where(playlistTracks.playlistId.equals(playlistId))
          ..orderBy([OrderingTerm.asc(playlistTracks.position)]);
    final rows = await query.get();
    return rows
        .map(
          (row) => PlaylistTrackWithSong(
            row.readTable(playlistTracks),
            row.readTable(songs),
          ),
        )
        .toList();
  }

  Stream<int> watchPlaylistCount() {
    final count = playlists.id.count();
    return (selectOnly(
      playlists,
    )..addColumns([count])).map((row) => row.read(count) ?? 0).watchSingle();
  }

  Future<int> countPlaylists() async {
    final count = playlists.id.count();
    final row = await (selectOnly(playlists)..addColumns([count])).getSingle();
    return row.read(count) ?? 0;
  }

  Future<int> createPlaylist(String name, int nowMs) {
    return into(playlists).insert(
      PlaylistsCompanion.insert(name: name, createdAt: nowMs, updatedAt: nowMs),
    );
  }

  Future<void> renamePlaylist(int id, String name, int nowMs) {
    return (update(playlists)..where((p) => p.id.equals(id))).write(
      PlaylistsCompanion(name: Value(name), updatedAt: Value(nowMs)),
    );
  }

  Future<void> deletePlaylist(int id) {
    return (delete(playlists)..where((p) => p.id.equals(id))).go();
  }

  /// Fija una playlist respetando el límite de negocio de forma transaccional.
  Future<void> pinPlaylist(int id, int nowMs) async {
    await transaction(() async {
      final all = await select(playlists).get();
      final target = all.where((p) => p.id == id).firstOrNull;
      if (target == null || target.isPinned) return;

      final pinned = all.where((p) => p.isPinned).toList();
      if (pinned.length >= AppConstants.maxPinnedPlaylists) {
        throw const PinLimitReachedException(AppConstants.maxPinnedPlaylists);
      }

      var position = 0;
      while (pinned.any((p) => p.pinnedPosition == position)) {
        position++;
      }
      await (update(playlists)..where((p) => p.id.equals(id))).write(
        PlaylistsCompanion(
          isPinned: const Value(true),
          pinnedPosition: Value(position),
        ),
      );
    });
  }

  Future<void> unpinPlaylist(int id) {
    return (update(playlists)..where((p) => p.id.equals(id))).write(
      const PlaylistsCompanion(
        isPinned: Value(false),
        pinnedPosition: Value(null),
      ),
    );
  }

  Future<void> addSongs(int playlistId, List<int> songIds, int nowMs) async {
    if (songIds.isEmpty) return;
    await transaction(() async {
      final existing = await (select(
        playlistTracks,
      )..where((t) => t.playlistId.equals(playlistId))).get();
      final existingIds = existing.map((t) => t.songId).toSet();
      var position = existing.fold<int>(
        -1,
        (max, t) => t.position > max ? t.position : max,
      );
      for (final songId in songIds) {
        if (existingIds.contains(songId)) continue;
        existingIds.add(songId);
        position++;
        await into(playlistTracks).insert(
          PlaylistTracksCompanion.insert(
            playlistId: playlistId,
            songId: songId,
            position: position,
            addedAt: nowMs,
          ),
        );
      }
      await (update(playlists)..where((p) => p.id.equals(playlistId))).write(
        PlaylistsCompanion(updatedAt: Value(nowMs)),
      );
    });
  }

  Future<void> removeSong(int playlistId, int songId, int nowMs) async {
    await transaction(() async {
      await (delete(playlistTracks)..where(
            (t) => t.playlistId.equals(playlistId) & t.songId.equals(songId),
          ))
          .go();
      final remaining =
          await (select(playlistTracks)
                ..where((t) => t.playlistId.equals(playlistId))
                ..orderBy([(t) => OrderingTerm.asc(t.position)]))
              .get();
      for (var i = 0; i < remaining.length; i++) {
        if (remaining[i].position == i) continue;
        await (update(playlistTracks)
              ..where((t) => t.id.equals(remaining[i].id)))
            .write(PlaylistTracksCompanion(position: Value(i)));
      }
      await (update(playlists)..where((p) => p.id.equals(playlistId))).write(
        PlaylistsCompanion(updatedAt: Value(nowMs)),
      );
    });
  }

  Future<List<PlaylistRow>> searchPlaylists(String query, int limit) {
    final pattern = '%${_escapeLike(query.trim().toLowerCase())}%';
    return (select(playlists)
          ..where((p) => p.name.lower().like(pattern, escapeChar: r'\'))
          ..orderBy([
            (p) => OrderingTerm.desc(p.isPinned),
            (p) => OrderingTerm.desc(p.updatedAt),
          ])
          ..limit(limit))
        .get();
  }
}

String _escapeLike(String input) {
  return input
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');
}
