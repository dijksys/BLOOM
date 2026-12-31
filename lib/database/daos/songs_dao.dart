import 'package:drift/drift.dart';

import '../bloom_database.dart';
import '../tables/tables.dart';

part 'songs_dao.g.dart';

@DriftAccessor(tables: [Songs])
class SongsDao extends DatabaseAccessor<BloomDatabase> with _$SongsDaoMixin {
  SongsDao(super.db);

  Stream<List<SongRow>> watchAvailableSongs({int? limit}) {
    final query = select(songs)
      ..where((s) => s.isAvailable.equals(true))
      ..orderBy([
        (s) => OrderingTerm.asc(s.title.collate(Collate.noCase)),
        (s) => OrderingTerm.asc(s.artist.collate(Collate.noCase)),
        (s) => OrderingTerm.asc(s.id),
      ]);
    if (limit != null) query.limit(limit);
    return query.watch();
  }

  Future<List<SongRow>> getAvailableSongs() {
    return (select(songs)
          ..where((s) => s.isAvailable.equals(true))
          ..orderBy([
            (s) => OrderingTerm.asc(s.title.collate(Collate.noCase)),
            (s) => OrderingTerm.asc(s.artist.collate(Collate.noCase)),
            (s) => OrderingTerm.asc(s.id),
          ]))
        .get();
  }

  Future<List<SongRow>> getAllSongs() => select(songs).get();

  Future<SongRow?> getSongById(int id) {
    return (select(songs)..where((s) => s.id.equals(id))).getSingleOrNull();
  }

  Future<List<SongRow>> getSongsByIds(List<int> ids) {
    if (ids.isEmpty) return Future.value(const []);
    return (select(songs)..where((s) => s.id.isIn(ids))).get();
  }

  Stream<int> watchAvailableCount() {
    final count = songs.id.count();
    return (selectOnly(songs)
          ..addColumns([count])
          ..where(songs.isAvailable.equals(true)))
        .map((row) => row.read(count) ?? 0)
        .watchSingle();
  }

  Future<int> countAvailable() async {
    final count = songs.id.count();
    final row =
        await (selectOnly(songs)
              ..addColumns([count])
              ..where(songs.isAvailable.equals(true)))
            .getSingle();
    return row.read(count) ?? 0;
  }

  Future<List<SongRow>> topPlayedSongs(int limit) {
    return (select(songs)
          ..where(
            (s) =>
                s.isAvailable.equals(true) & s.playCount.isBiggerThanValue(0),
          )
          ..orderBy([
            (s) => OrderingTerm.desc(s.playCount),
            (s) => OrderingTerm.desc(s.lastPlayedAt),
            (s) => OrderingTerm.asc(s.title.collate(Collate.noCase)),
          ])
          ..limit(limit))
        .get();
  }

  Future<List<SongRow>> searchSongs(String query, int limit) {
    final pattern = '%${_escapeLike(query.trim().toLowerCase())}%';
    return (select(songs)
          ..where(
            (s) =>
                s.isAvailable.equals(true) &
                (s.title.lower().like(pattern, escapeChar: r'\') |
                    s.artist.lower().like(pattern, escapeChar: r'\') |
                    s.album.lower().like(pattern, escapeChar: r'\')),
          )
          ..orderBy([
            (s) => OrderingTerm.asc(s.title.collate(Collate.noCase)),
            (s) => OrderingTerm.asc(s.artist.collate(Collate.noCase)),
          ])
          ..limit(limit))
        .get();
  }

  Future<int> insertSong(SongsCompanion entry) {
    return into(songs).insert(entry);
  }

  Future<void> updateSong(int id, SongsCompanion entry) {
    return (update(songs)..where((s) => s.id.equals(id))).write(entry);
  }

  Future<void> markUnavailable(List<int> ids) async {
    if (ids.isEmpty) return;
    await (update(songs)..where((s) => s.id.isIn(ids))).write(
      const SongsCompanion(isAvailable: Value(false)),
    );
  }

  Future<void> incrementPlayCount(int songId, int playedAtMs) async {
    await customUpdate(
      'UPDATE songs SET play_count = play_count + 1, last_played_at = ? WHERE id = ?',
      variables: [Variable.withInt(playedAtMs), Variable.withInt(songId)],
      updates: {songs},
      updateKind: UpdateKind.update,
    );
  }
}

String _escapeLike(String input) {
  return input
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');
}
