import '../../../core/errors/app_exceptions.dart';
import '../../music_library/domain/song.dart';

/// Playlist de la biblioteca local con datos derivados para la interfaz.
class Playlist {
  const Playlist({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    required this.isPinned,
    this.pinnedPosition,
    this.trackCount = 0,
    this.coverSongs = const [],
  });

  final int id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isPinned;
  final int? pinnedPosition;
  final int trackCount;

  /// Hasta cuatro canciones disponibles para componer la portada.
  final List<Song> coverSongs;
}

/// Canción dentro de una playlist, en el orden definido por el usuario.
class PlaylistTrackEntry {
  const PlaylistTrackEntry({required this.song, required this.position});

  final Song song;
  final int position;
}

/// Texto legible de cantidad de playlists.
String playlistCountLabel(int count) =>
    count == 1 ? '1 playlist' : '$count playlists';

/// Texto legible de cantidad de canciones.
String trackCountLabel(int count) =>
    count == 1 ? '1 canción' : '$count canciones';

/// Valida y normaliza nombres de playlist.
String normalizePlaylistName(String raw) {
  final name = raw.trim();
  if (name.isEmpty) throw const InvalidPlaylistNameException();
  return name;
}

/// Ordena playlists: fijadas primero (por `pinnedPosition`) y luego por última
/// modificación descendente.
List<Playlist> sortPlaylists(List<Playlist> playlists) {
  final sorted = [...playlists];
  sorted.sort((a, b) {
    if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
    if (a.isPinned && b.isPinned) {
      final pa = a.pinnedPosition ?? 1 << 30;
      final pb = b.pinnedPosition ?? 1 << 30;
      if (pa != pb) return pa.compareTo(pb);
    }
    final byUpdated = b.updatedAt.compareTo(a.updatedAt);
    if (byUpdated != 0) return byUpdated;
    final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    if (byName != 0) return byName;
    return a.id.compareTo(b.id);
  });
  return sorted;
}
