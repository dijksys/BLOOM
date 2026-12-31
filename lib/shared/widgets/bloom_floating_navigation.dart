import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/app_tabs.dart';
import '../../app/app_theme.dart';
import 'bloom_floating_surface.dart';

/// Medidas únicas del overlay inferior flotante (navegación + mini reproductor)
/// y del espacio de scroll que necesitan las pantallas para que su última fila
/// quede por encima de las píldoras.
abstract final class BloomFloatingNavigationMetrics {
  static const double navHeight = 64;
  static const double settingsPillWidth = 64;
  static const double pillHorizontalGap = 14;
  static const double miniPlayerHeight = 64;
  static const double miniPlayerToNavGap = 16;
  static const double overlayTopPadding = 4;
  static const double overlayBottomPadding = 12;
  static const double overlayHorizontalPadding = 16;

  /// Margen adicional tras el overlay para respirar al final del scroll.
  static const double contentExtraBottom = 16;

  /// Altura total ocupada por el overlay desde el borde inferior de la
  /// pantalla, incluyendo el área segura del sistema.
  static double overlayHeight(
    BuildContext context, {
    required bool hasMiniPlayer,
  }) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    return overlayTopPadding +
        (hasMiniPlayer ? miniPlayerHeight + miniPlayerToNavGap : 0) +
        navHeight +
        overlayBottomPadding +
        bottomInset;
  }

  /// Padding inferior que deben reservar las listas desplazables para que su
  /// último elemento pueda quedar completamente visible sobre las píldoras.
  static double contentBottomPadding(
    BuildContext context, {
    required bool hasMiniPlayer,
    double extra = contentExtraBottom,
  }) {
    return overlayHeight(context, hasMiniPlayer: hasMiniPlayer) + extra;
  }
}

/// Navegación global de BLOOM: píldora principal (Inicio, Música, Playlists,
/// Buscar) y píldora circular independiente de Ajustes.
///
/// Se comparte entre `AppShell` y `FullPlayerPage`. Actualiza
/// [selectedTabProvider] y, si se proporciona [onTabSelected], notifica la
/// selección para que el reproductor completo pueda cerrarse.
class BloomFloatingNavigation extends ConsumerWidget {
  const BloomFloatingNavigation({super.key, this.onTabSelected});

  final void Function(int tabIndex)? onTabSelected;

  static const int homeIndex = 0;
  static const int musicIndex = 1;
  static const int playlistsIndex = 2;
  static const int searchIndex = 3;
  static const int settingsIndex = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedTabProvider);

    void select(int index) {
      ref.read(selectedTabProvider.notifier).select(index);
      onTabSelected?.call(index);
    }

    return Row(
      children: [
        Expanded(
          child: BloomFloatingSurface(
            child: Row(
              children: [
                Expanded(
                  child: _NavItem(
                    key: const ValueKey('nav-home'),
                    icon: LucideIcons.house,
                    label: 'Inicio',
                    selected: selected == homeIndex,
                    onTap: () => select(homeIndex),
                  ),
                ),
                Expanded(
                  child: _NavItem(
                    key: const ValueKey('nav-music'),
                    icon: LucideIcons.music2,
                    label: 'Música',
                    selected: selected == musicIndex,
                    onTap: () => select(musicIndex),
                  ),
                ),
                Expanded(
                  child: _NavItem(
                    key: const ValueKey('nav-playlists'),
                    icon: LucideIcons.listMusic,
                    label: 'Playlists',
                    selected: selected == playlistsIndex,
                    onTap: () => select(playlistsIndex),
                  ),
                ),
                Expanded(
                  child: _NavItem(
                    key: const ValueKey('nav-search'),
                    icon: LucideIcons.search,
                    label: 'Buscar',
                    selected: selected == searchIndex,
                    onTap: () => select(searchIndex),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: BloomFloatingNavigationMetrics.pillHorizontalGap),
        SizedBox(
          width: BloomFloatingNavigationMetrics.settingsPillWidth,
          child: BloomFloatingSurface(
            child: _NavItem(
              key: const ValueKey('nav-settings'),
              icon: LucideIcons.settings,
              label: 'Ajustes',
              selected: selected == settingsIndex,
              onTap: () => select(settingsIndex),
            ),
          ),
        ),
      ],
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
          height: BloomFloatingNavigationMetrics.navHeight,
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
