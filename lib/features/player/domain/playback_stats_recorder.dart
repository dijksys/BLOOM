import '../../music_library/domain/music_library_repository.dart';
import 'playback_state.dart';

/// Registro de actividad de reproducción (historial y contadores).
abstract interface class PlaybackStatsRecorder {
  Future<int> startSession({
    required int songId,
    required int? playlistId,
    required DateTime startedAt,
  });

  Future<void> updateSession({
    required int sessionId,
    required int listenedMs,
    required bool completed,
  });

  Future<void> recordValidPlay({
    required int sessionId,
    required int songId,
    required int listenedMs,
    required bool completed,
    required DateTime playedAt,
  });
}

/// Carga pistas disponibles para restaurar la cola tras un reinicio.
abstract interface class PlaybackTrackLoader {
  Future<List<PlaybackTrack>> loadAvailableTracks(List<int> songIds);
}

class RepositoryPlaybackTrackLoader implements PlaybackTrackLoader {
  RepositoryPlaybackTrackLoader(this._songs);

  final MusicLibraryRepository _songs;

  @override
  Future<List<PlaybackTrack>> loadAvailableTracks(List<int> songIds) async {
    if (songIds.isEmpty) return const [];
    final songs = await _songs.getSongsByIds(songIds);
    return [
      for (final song in songs)
        if (song.isAvailable) PlaybackTrack.fromSong(song),
    ];
  }
}
