import '../../music_library/domain/song.dart';
import '../../playlists/domain/playlist.dart';

/// Elemento de "Más escuchadas": una canción o una playlist con actividad real.
sealed class TopItem {
  const TopItem();

  int get playCount;
  int? get lastPlayedAt;
  String get title;
}

class TopSongItem extends TopItem {
  const TopSongItem({required this.song, this.lastPlayedAt});

  final Song song;
  @override
  final int? lastPlayedAt;

  @override
  int get playCount => song.playCount;

  @override
  String get title => song.title;
}

class TopPlaylistItem extends TopItem {
  const TopPlaylistItem({
    required this.playlist,
    required this.playCount,
    this.lastPlayedAt,
  });

  final Playlist playlist;
  @override
  final int playCount;
  @override
  final int? lastPlayedAt;

  @override
  String get title => playlist.name;
}

/// Datos reales de la biblioteca para el encabezado de Inicio.
class HomeOverview {
  const HomeOverview({
    required this.songCount,
    required this.playlistCount,
    this.lastUpdatedAt,
  });

  final int songCount;
  final int playlistCount;
  final int? lastUpdatedAt;
}

abstract interface class HomeRepository {
  Stream<HomeOverview> watchOverview();

  /// Elementos con reproducciones registradas, ya ordenados por popularidad.
  Stream<List<TopItem>> watchTopPlayed({int limit});
}
