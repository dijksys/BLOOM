import '../../music_library/domain/song.dart';
import '../../playlists/domain/playlist.dart';

class SearchResults {
  const SearchResults({
    required this.query,
    this.songs = const [],
    this.playlists = const [],
  });

  final String query;
  final List<Song> songs;
  final List<Playlist> playlists;

  bool get isEmpty => songs.isEmpty && playlists.isEmpty;
}

class SearchHistoryEntry {
  const SearchHistoryEntry({
    required this.id,
    required this.query,
    required this.createdAt,
  });

  final int id;
  final String query;
  final DateTime createdAt;
}

/// Búsqueda local y su historial persistente.
abstract interface class SearchRepository {
  Future<SearchResults> search(String query);

  Stream<List<SearchHistoryEntry>> watchRecentSearches();

  /// Guarda una búsqueda no vacía; ignora duplicados consecutivos.
  Future<void> saveSearch(String query);

  Future<void> removeSearch(int id);

  Future<void> clearHistory();
}
