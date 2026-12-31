import 'package:drift/drift.dart';

import '../bloom_database.dart';
import '../tables/tables.dart';

part 'playback_dao.g.dart';

@DriftAccessor(tables: [PlaybackHistory, Songs])
class PlaybackDao extends DatabaseAccessor<BloomDatabase>
    with _$PlaybackDaoMixin {
  PlaybackDao(super.db);

  Future<int> createSession({
    required int? songId,
    required int? playlistId,
    required int startedAtMs,
  }) {
    return into(playbackHistory).insert(
      PlaybackHistoryCompanion.insert(
        songId: Value(songId),
        playlistId: Value(playlistId),
        startedAt: startedAtMs,
      ),
    );
  }

  Future<void> updateSession(
    int sessionId, {
    required int listenedMs,
    required bool completed,
  }) {
    return (update(
      playbackHistory,
    )..where((h) => h.id.equals(sessionId))).write(
      PlaybackHistoryCompanion(
        listenedMs: Value(listenedMs),
        completed: Value(completed),
      ),
    );
  }

  /// Marca una sesión como reproducción válida una única vez e incrementa el
  /// contador de la canción. Devuelve `true` si la sesión se contabilizó.
  Future<bool> countValidPlay({
    required int sessionId,
    required int songId,
    required int listenedMs,
    required bool completed,
    required int playedAtMs,
  }) async {
    return transaction(() async {
      final session = await (select(
        playbackHistory,
      )..where((h) => h.id.equals(sessionId))).getSingleOrNull();
      if (session == null || session.countedAsPlay) return false;

      await (update(
        playbackHistory,
      )..where((h) => h.id.equals(sessionId))).write(
        PlaybackHistoryCompanion(
          listenedMs: Value(listenedMs),
          completed: Value(completed || session.completed),
          countedAsPlay: const Value(true),
        ),
      );
      await customUpdate(
        'UPDATE songs SET play_count = play_count + 1, last_played_at = ? WHERE id = ?',
        variables: [Variable.withInt(playedAtMs), Variable.withInt(songId)],
        updates: {songs},
        updateKind: UpdateKind.update,
      );
      return true;
    });
  }

  Future<PlaybackHistoryRow?> getSession(int id) {
    return (select(
      playbackHistory,
    )..where((h) => h.id.equals(id))).getSingleOrNull();
  }

  Future<List<PlaybackHistoryRow>> getSessionsForSong(int songId) {
    return (select(
      playbackHistory,
    )..where((h) => h.songId.equals(songId))).get();
  }
}
