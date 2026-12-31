import '../../../core/constants/app_constants.dart';
import '../../../database/bloom_database.dart';
import '../../music_library/data/song_mapper.dart';
import '../../playlists/data/drift_playlist_repository.dart';
import '../domain/home_repository.dart';
import '../domain/popularity_service.dart';

class DriftHomeRepository implements HomeRepository {
  DriftHomeRepository(
    this._db,
    this._playlists, {
    PopularityService popularity = const PopularityService(),
  }) : _popularity = popularity;

  final BloomDatabase _db;
  final DriftPlaylistRepository _playlists;
  final PopularityService _popularity;

  @override
  Stream<HomeOverview> watchOverview() {
    final trigger = _db
        .customSelect(
          'SELECT 1',
          readsFrom: {_db.songs, _db.playlists, _db.appPreferences},
        )
        .watch();
    return trigger.asyncMap((_) => _loadOverview());
  }

  Future<HomeOverview> _loadOverview() async {
    final songCount = await _db.songsDao.countAvailable();
    final playlistCount = await _db.playlistsDao.countPlaylists();
    final raw = await _db.preferencesDao.getValue(
      AppConstants.prefLibraryLastUpdated,
    );
    return HomeOverview(
      songCount: songCount,
      playlistCount: playlistCount,
      lastUpdatedAt: int.tryParse(raw ?? ''),
    );
  }

  @override
  Stream<List<TopItem>> watchTopPlayed({
    int limit = AppConstants.topPlayedLimit,
  }) {
    final trigger = _db
        .customSelect(
          'SELECT 1',
          readsFrom: {
            _db.songs,
            _db.playlists,
            _db.playlistTracks,
            _db.playbackHistory,
          },
        )
        .watch();
    return trigger.asyncMap((_) => _loadTopPlayed(limit));
  }

  Future<List<TopItem>> _loadTopPlayed(int limit) async {
    final fetchLimit = limit < AppConstants.topPlayedLimit
        ? AppConstants.topPlayedLimit
        : limit;
    final songRows = await _db.songsDao.topPlayedSongs(fetchLimit);
    final candidates = <TopItem>[
      for (final row in songRows)
        TopSongItem(song: songFromRow(row), lastPlayedAt: row.lastPlayedAt),
    ];

    final playlistPlayRows = await _db
        .customSelect(
          'SELECT playlist_id, COUNT(*) AS plays, MAX(started_at) AS last_played '
          'FROM playback_history '
          'WHERE counted_as_play = 1 AND playlist_id IS NOT NULL '
          'GROUP BY playlist_id',
          readsFrom: {_db.playbackHistory},
        )
        .get();
    if (playlistPlayRows.isNotEmpty) {
      final playlistIds = [
        for (final row in playlistPlayRows) row.read<int>('playlist_id'),
      ];
      final playlistRows = await (_db.select(
        _db.playlists,
      )..where((p) => p.id.isIn(playlistIds))).get();
      final hydrated = await _playlists.hydratePlaylists(playlistRows);
      final playsById = {
        for (final row in playlistPlayRows)
          row.read<int>('playlist_id'): (
            row.read<int>('plays'),
            row.readNullable<int>('last_played'),
          ),
      };
      for (final playlist in hydrated) {
        final plays = playsById[playlist.id];
        if (plays == null) continue;
        candidates.add(
          TopPlaylistItem(
            playlist: playlist,
            playCount: plays.$1,
            lastPlayedAt: plays.$2,
          ),
        );
      }
    }

    return _popularity.rank(candidates).take(limit).toList(growable: false);
  }
}
