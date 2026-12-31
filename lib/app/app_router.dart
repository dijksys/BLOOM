import 'package:material_ui/material_ui.dart';

import '../features/player/presentation/full_player_page.dart';
import '../features/playlists/presentation/add_songs_page.dart';
import '../features/playlists/presentation/playlist_detail_page.dart';

abstract final class AppRoutes {
  static const String player = '/player';
  static const String playlist = '/playlist';
  static const String playlistAddSongs = '/playlist/add-songs';
}

Route<dynamic>? onGenerateAppRoute(RouteSettings settings) {
  switch (settings.name) {
    case AppRoutes.player:
      return MaterialPageRoute<void>(
        settings: settings,
        fullscreenDialog: true,
        builder: (_) => const FullPlayerPage(),
      );
    case AppRoutes.playlist:
      final id = settings.arguments;
      if (id is! int) return null;
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => PlaylistDetailPage(playlistId: id),
      );
    case AppRoutes.playlistAddSongs:
      final id = settings.arguments;
      if (id is! int) return null;
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => AddSongsPage(playlistId: id),
      );
    default:
      return null;
  }
}
