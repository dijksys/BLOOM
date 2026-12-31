import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_router.dart';
import '../../../app/app_theme.dart';
import '../../../shared/widgets/artwork.dart';
import '../../music_library/domain/song.dart';
import 'player_providers.dart';
import 'player_transition.dart';

/// Reproductor compacto en forma de píldora sobre la navegación inferior.
///
/// La superficie de la píldora es el Hero de origen de la transición hacia
/// `PlayerCard`; el contenido (portada, textos y botones) queda fuera del Hero
/// y se desvanece con la `secondaryAnimation` de la ruta de AppShell.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  static const double height = 64;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Solo se reconstruye al cambiar la pista o play/pausa, no en cada tick
    // de posición.
    final (track, playing) = ref.watch(
      playbackStateProvider.select(
        (state) => (state.currentTrack, state.playing),
      ),
    );
    if (track == null) return const SizedBox.shrink();
    final controller = ref.read(playbackControllerProvider);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    Widget surface = const BloomPlayerHeroSurface(
      key: ValueKey('mini-player-surface'),
      borderRadius: BloomPlayerHeroMetrics.pillRadius,
      color: BloomPlayerHeroMetrics.pillColor,
      borderColor: BloomPlayerHeroMetrics.borderColor,
      boxShadow: BloomPlayerHeroMetrics.pillShadows,
    );
    if (!disableAnimations) {
      surface = Hero(
        tag: BloomPlayerHeroTags.surface,
        createRectTween: BloomPlayerHeroFlight.rectTween,
        flightShuttleBuilder: BloomPlayerHeroFlight.shuttleBuilder,
        child: surface,
      );
    }

    return Semantics(
      label: 'Reproductor compacto',
      button: true,
      child: GestureDetector(
        key: const ValueKey('mini-player'),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          // Evita apilar varias rutas del reproductor si se pulsa repetido.
          final route = ModalRoute.of(context);
          if (route != null && !route.isCurrent) return;
          Navigator.of(context).pushNamed(AppRoutes.player);
        },
        child: SizedBox(
          height: height,
          child: Stack(
            children: [
              Positioned.fill(child: surface),
              Positioned.fill(
                child: BloomMiniPlayerContentFade(
                  key: BloomPlayerHeroTags.miniContent,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 7, right: 4),
                    child: Row(
                      children: [
                        Artwork(
                          contentUri: track.contentUri,
                          cacheKey: artworkCacheKey(
                            track.songId,
                            track.modifiedAt,
                          ),
                          size: 50,
                          borderRadius: 14,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                track.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: BloomColors.textPrimary,
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                track.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: BloomColors.textSecondary,
                                  height: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _PlayerIconButton(
                          key: const ValueKey('mini-play-pause'),
                          icon: playing ? LucideIcons.pause : LucideIcons.play,
                          tooltip: playing ? 'Pausar' : 'Reproducir',
                          onPressed: controller.togglePlayPause,
                        ),
                        _PlayerIconButton(
                          key: const ValueKey('mini-next'),
                          icon: LucideIcons.skipForward,
                          tooltip: 'Siguiente',
                          onPressed: controller.next,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayerIconButton extends StatelessWidget {
  const _PlayerIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final Future<void> Function() onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon, size: 22, color: BloomColors.textPrimary),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 42, height: 42),
      visualDensity: VisualDensity.compact,
    );
  }
}
