import '../../../core/constants/app_constants.dart';
import 'home_repository.dart';

/// Servicio de dominio que clasifica canciones y playlists por popularidad.
///
/// Criterios: reproducciones válidas descendente, última reproducción más
/// reciente como desempate, título y tipo/id para un orden determinista.
class PopularityService {
  const PopularityService({this.limit = AppConstants.topPlayedLimit});

  final int limit;

  List<TopItem> rank(Iterable<TopItem> candidates) {
    final valid = candidates.where((item) => item.playCount > 0).toList();
    valid.sort((a, b) {
      final byCount = b.playCount.compareTo(a.playCount);
      if (byCount != 0) return byCount;
      final byLast = _compareLastPlayed(b.lastPlayedAt, a.lastPlayedAt);
      if (byLast != 0) return byLast;
      final byTitle = a.title.toLowerCase().compareTo(b.title.toLowerCase());
      if (byTitle != 0) return byTitle;
      final aKey = '${a is TopSongItem ? 0 : 1}:${_idOf(a)}';
      final bKey = '${b is TopSongItem ? 0 : 1}:${_idOf(b)}';
      return aKey.compareTo(bKey);
    });
    return valid.take(limit).toList(growable: false);
  }

  int _compareLastPlayed(int? a, int? b) {
    if (a == null && b == null) return 0;
    if (a == null) return -1;
    if (b == null) return 1;
    return a.compareTo(b);
  }

  int _idOf(TopItem item) => switch (item) {
    TopSongItem(:final song) => song.id,
    TopPlaylistItem(:final playlist) => playlist.id,
  };
}
