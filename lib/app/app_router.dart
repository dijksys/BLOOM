import 'package:material_ui/material_ui.dart';

import '../features/player/presentation/full_player_page.dart';
import 'app_shell.dart';
import '../features/player/presentation/player_transition.dart';
import '../features/playlists/presentation/add_songs_page.dart';
import '../features/playlists/presentation/playlist_detail_page.dart';

abstract final class AppRoutes {
  /// Ruta inicial de AppShell (contenido + overlay flotante).
  static const String shell = '/';
  static const String player = '/player';
  static const String playlist = '/playlist';
  static const String playlistAddSongs = '/playlist/add-songs';
}

Route<dynamic>? onGenerateAppRoute(RouteSettings settings) {
  switch (settings.name) {
    case AppRoutes.shell:
      // AppShell se monta en una PageRoute para que la ruta del reproductor
      // (también PageRoute) pueda animar su secondaryAnimation y desvanecer
      // el contenido compacto del MiniPlayer durante la expansión.
      return PageRouteBuilder<void>(
        settings: settings,
        pageBuilder: (context, animation, secondaryAnimation) =>
            const AppShell(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            child,
      );
    case AppRoutes.player:
      // Ruta propia del reproductor: Hero transforma la superficie entre la
      // píldora y la tarjeta; el fundido de página solo aporta continuidad al
      // fondo y a la navegación de destino (sin FadeUpwards ni desplazamientos).
      return PageRouteBuilder<void>(
        settings: settings,
        transitionDuration: BloomPlayerHeroMetrics.expandDuration,
        reverseTransitionDuration: BloomPlayerHeroMetrics.collapseDuration,
        pageBuilder: (context, animation, secondaryAnimation) =>
            const FullPlayerPage(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          if (MediaQuery.disableAnimationsOf(context)) return child;
          final curved = animation.drive(
            CurveTween(curve: BloomPlayerHeroMetrics.pageCurve),
          );
          return FadeTransition(opacity: curved, child: child);
        },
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
