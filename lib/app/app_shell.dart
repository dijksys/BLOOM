import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../features/home/presentation/home_page.dart';
import '../features/music_library/presentation/library_controller.dart';
import '../features/music_library/presentation/music_page.dart';
import '../features/player/presentation/mini_player.dart';
import '../features/player/presentation/player_providers.dart';
import '../features/playlists/presentation/playlists_page.dart';
import '../features/search/presentation/search_page.dart';
import '../features/settings/presentation/settings_page.dart';
import 'app_tabs.dart';
import 'app_theme.dart';

/// Estructura persistente: contenido + reproductor compacto + dos píldoras
/// de navegación independientes.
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
    final hasTrack = ref.watch(
      playbackStateProvider.select((state) => state.hasTrack),
    );
    final selectTab = ref.read(selectedTabProvider.notifier).select;
    // Con el teclado abierto se libera espacio para el contenido (búsqueda).
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      backgroundColor: BloomColors.background,
      body: Column(
        children: [
          Expanded(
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
            ColoredBox(
              color: BloomColors.background,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasTrack) ...[
                        const MiniPlayer(),
                        const SizedBox(height: 16),
                      ],
                      Row(
                        children: [
                          Expanded(
                            child: _NavPill(
                              child: Row(
                                children: [
                                  Expanded(
                                    child: _NavItem(
                                      key: const ValueKey('nav-home'),
                                      icon: LucideIcons.house,
                                      label: 'Inicio',
                                      selected: tab == 0,
                                      onTap: () => selectTab(0),
                                    ),
                                  ),
                                  Expanded(
                                    child: _NavItem(
                                      key: const ValueKey('nav-music'),
                                      icon: LucideIcons.music2,
                                      label: 'Música',
                                      selected: tab == 1,
                                      onTap: () => selectTab(1),
                                    ),
                                  ),
                                  Expanded(
                                    child: _NavItem(
                                      key: const ValueKey('nav-playlists'),
                                      icon: LucideIcons.listMusic,
                                      label: 'Playlists',
                                      selected: tab == 2,
                                      onTap: () => selectTab(2),
                                    ),
                                  ),
                                  Expanded(
                                    child: _NavItem(
                                      key: const ValueKey('nav-search'),
                                      icon: LucideIcons.search,
                                      label: 'Buscar',
                                      selected: tab == 3,
                                      onTap: () => selectTab(3),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          SizedBox(
                            width: 64,
                            child: _NavPill(
                              child: _NavItem(
                                key: const ValueKey('nav-settings'),
                                icon: LucideIcons.settings,
                                label: 'Ajustes',
                                selected: tab == 4,
                                onTap: () => selectTab(4),
                              ),
                            ),
                          ),
                        ],
                      ),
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

class _NavPill extends StatelessWidget {
  const _NavPill({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      decoration: BoxDecoration(
        color: BloomColors.surface,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: BloomColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 18,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 28,
        containedInkWell: false,
        child: SizedBox(
          height: 64,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 22,
                color: selected
                    ? BloomColors.textPrimary
                    : const Color(0xFFADADAD),
              ),
              const SizedBox(height: 3),
              Container(
                width: 4,
                height: 4,
                decoration: BoxDecoration(
                  color: selected
                      ? BloomColors.textPrimary
                      : Colors.transparent,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
