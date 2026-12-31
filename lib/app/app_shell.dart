import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/home/presentation/home_page.dart';
import '../features/music_library/presentation/library_controller.dart';
import '../features/music_library/presentation/music_page.dart';
import '../features/player/presentation/mini_player.dart';
import '../features/player/presentation/player_providers.dart';
import '../features/playlists/presentation/playlists_page.dart';
import '../features/search/presentation/search_page.dart';
import '../features/settings/presentation/settings_page.dart';
import '../shared/widgets/bloom_floating_navigation.dart';
import 'app_tabs.dart';
import 'app_theme.dart';

/// Estructura persistente de BLOOM: el contenido ocupa toda la pantalla y el
/// reproductor compacto + la navegación flotante se dibujan encima en un
/// overlay transparente, de modo que las listas pasan por detrás.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(libraryControllerProvider.notifier).initialize();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tab = ref.watch(selectedTabProvider);
    final hasTrack = ref.watch(hasTrackProvider);
    // Con el teclado abierto se oculta el overlay para liberar espacio.
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      backgroundColor: BloomColors.background,
      body: Stack(
        children: [
          Positioned.fill(
            child: SafeArea(
              bottom: false,
              child: IndexedStack(
                index: tab,
                children: const [
                  HomePage(),
                  MusicPage(),
                  PlaylistsPage(),
                  SearchPage(),
                  SettingsPage(),
                ],
              ),
            ),
          ),
          if (!keyboardOpen)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    BloomFloatingNavigationMetrics.overlayHorizontalPadding,
                    BloomFloatingNavigationMetrics.overlayTopPadding,
                    BloomFloatingNavigationMetrics.overlayHorizontalPadding,
                    BloomFloatingNavigationMetrics.overlayBottomPadding,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasTrack) ...[
                        const MiniPlayer(),
                        const SizedBox(
                          height:
                              BloomFloatingNavigationMetrics.miniPlayerToNavGap,
                        ),
                      ],
                      const BloomFloatingNavigation(),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
