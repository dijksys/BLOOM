import '../../../core/constants/app_constants.dart';
import '../../../database/bloom_database.dart';
import '../../music_library/data/song_mapper.dart';
import '../../playlists/data/drift_playlist_repository.dart';
import '../domain/search_repository.dart';

class DriftSearchRepository implements SearchRepository {
  DriftSearchRepository(this._db, this._playlists);

  final BloomDatabase _db;
  final DriftPlaylistRepository _playlists;

  @override
  Future<SearchResults> search(String rawQuery) async {
    final query = rawQuery.trim();
    if (query.isEmpty) {
      return SearchResults(query: query);
    }
    final songs = await _db.songsDao.searchSongs(
      query,
      AppConstants.searchResultsLimit,
    );
    final playlistRows = await _db.playlistsDao.searchPlaylists(
      query,
      AppConstants.searchResultsLimit,
    );
    final playlists = await _playlists.hydratePlaylists(playlistRows);
    return SearchResults(
      query: query,
      songs: songs.map(songFromRow).toList(growable: false),
      playlists: playlists,
    );
  }

  @override
  Stream<List<SearchHistoryEntry>> watchRecentSearches() {
    return _db.searchDao.watchRecent().map(
      (rows) => rows
          .map(
            (row) => SearchHistoryEntry(
              id: row.id,
              query: row.query,
              createdAt: DateTime.fromMillisecondsSinceEpoch(row.createdAt),
            ),
          )
          .toList(growable: false),
    );
  }

  @override
  Future<void> saveSearch(String query) {
    return _db.searchDao.addQuery(query, DateTime.now().millisecondsSinceEpoch);
  }

  @override
  Future<void> removeSearch(int id) => _db.searchDao.deleteEntry(id);

  @override
  Future<void> clearHistory() => _db.searchDao.clearAll();
}
