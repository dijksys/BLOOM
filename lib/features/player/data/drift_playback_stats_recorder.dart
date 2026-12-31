import '../../../database/bloom_database.dart';
import '../domain/playback_stats_recorder.dart';

class DriftPlaybackStatsRecorder implements PlaybackStatsRecorder {
  DriftPlaybackStatsRecorder(this._db);

  final BloomDatabase _db;

  @override
  Future<int> startSession({
    required int songId,
    required int? playlistId,
    required DateTime startedAt,
  }) {
    return _db.playbackDao.createSession(
      songId: songId,
      playlistId: playlistId,
      startedAtMs: startedAt.millisecondsSinceEpoch,
    );
  }

  @override
  Future<void> updateSession({
    required int sessionId,
    required int listenedMs,
    required bool completed,
  }) {
    return _db.playbackDao.updateSession(
      sessionId,
      listenedMs: listenedMs,
      completed: completed,
    );
  }

  @override
  Future<void> recordValidPlay({
    required int sessionId,
    required int songId,
    required int listenedMs,
    required bool completed,
    required DateTime playedAt,
  }) async {
    await _db.playbackDao.countValidPlay(
      sessionId: sessionId,
      songId: songId,
      listenedMs: listenedMs,
      completed: completed,
      playedAtMs: playedAt.millisecondsSinceEpoch,
    );
  }
}
