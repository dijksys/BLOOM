import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/artwork.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../music_library/domain/song.dart';
import '../../domain/audio_format_info.dart';
import '../../domain/playback_state.dart';
import '../player_providers.dart';
import '../player_transition.dart';

/// Tarjeta independiente del reproductor a pantalla completa.
///
/// Contiene encabezado, portada, información de la canción, progreso,
/// metadatos técnicos y controles. La navegación global de BLOOM queda fuera
/// de esta tarjeta (en `FullPlayerPage`).
class PlayerCard extends ConsumerStatefulWidget {
  const PlayerCard({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  ConsumerState<PlayerCard> createState() => _PlayerCardState();
}

class _PlayerCardState extends ConsumerState<PlayerCard> {
  double? _dragValueMs;

  static const double _horizontalPadding = 18;
  static const double _verticalPadding = 16;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(playbackStateProvider);
    final track = state.currentTrack;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    Widget surface = const BloomPlayerHeroSurface(
      key: ValueKey('player-card-surface'),
      borderRadius: BloomPlayerHeroMetrics.cardRadius,
      color: BloomPlayerHeroMetrics.cardColor,
      borderColor: BloomPlayerHeroMetrics.borderColor,
      boxShadow: BloomPlayerHeroMetrics.cardShadows,
    );
    if (!disableAnimations) {
      surface = Hero(
        tag: BloomPlayerHeroTags.surface,
        createRectTween: BloomPlayerHeroFlight.rectTween,
        flightShuttleBuilder: BloomPlayerHeroFlight.shuttleBuilder,
        child: surface,
      );
    }

    return ClipRRect(
      key: const ValueKey('player-card'),
      borderRadius: BorderRadius.circular(BloomPlayerHeroMetrics.cardRadius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(child: surface),
          Positioned.fill(
            child: BloomPlayerReveal(
              key: BloomPlayerHeroTags.cardContent,
              animation: ModalRoute.of(context)?.animation,
              child: track == null
                  ? _buildEmptyState(context)
                  : _buildPlayer(context, state, track),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: _PlayerHeader(onBack: widget.onBack),
        ),
        const Expanded(
          child: Center(
            child: SingleChildScrollView(
              child: EmptyState(
                icon: LucideIcons.headphones,
                title: 'Nada en reproducción',
                message:
                    'Elige una canción desde Inicio, Música, una playlist '
                    'o Buscar para empezar a escuchar.',
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPlayer(
    BuildContext context,
    PlaybackState state,
    PlaybackTrack track,
  ) {
    final controller = ref.read(playbackControllerProvider);
    final durationMs = state.duration.inMilliseconds;
    final maxMs = durationMs > 0 ? durationMs.toDouble() : 1.0;
    final livePositionMs = state.position.inMilliseconds.clamp(
      0,
      durationMs > 0 ? durationMs : 0,
    );
    final positionMs = (_dragValueMs ?? livePositionMs.toDouble()).clamp(
      0.0,
      maxMs,
    );
    final technical =
        AudioFormatInfo.describe(
          mimeType: track.mimeType,
          codec: track.codec,
          fileName: track.fileName,
          bitrateBps: track.bitrateBps,
          sampleRateHz: track.sampleRateHz,
          bitDepth: track.bitDepth,
        ) ??
        'Información técnica no disponible';

    return LayoutBuilder(
      builder: (context, constraints) {
        // En tarjetas estrechas (p. ej. 320 dp de pantalla) se reduce el
        // padding lateral para que los cinco controles quepan sin desbordar.
        final horizontalPadding = constraints.maxWidth < 300
            ? 12.0
            : _horizontalPadding;
        final innerWidth = math.max(
          0.0,
          constraints.maxWidth - horizontalPadding * 2,
        );
        final innerHeight = constraints.maxHeight.isFinite
            ? math.max(0.0, constraints.maxHeight - _verticalPadding * 2)
            : double.infinity;

        // Portada: 86 % del ancho útil de la tarjeta, con tope de 320 dp.
        final preferredArtwork = math.min(innerWidth * 0.86, 320.0);
        // Altura aproximada del resto de contenido con sus separaciones
        // mínimas; si la tarjeta es baja, la portada se adapta antes de
        // recurrir al scroll interno.
        const estimatedOtherHeight = 282.0;
        var artworkSize = preferredArtwork;
        if (innerHeight.isFinite &&
            innerHeight - estimatedOtherHeight < artworkSize) {
          artworkSize = math.max(160.0, innerHeight - estimatedOtherHeight);
        }
        artworkSize = math.min(artworkSize, innerWidth);

        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: _verticalPadding,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: innerHeight.isFinite ? innerHeight : 0,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: _PlayerHeader(onBack: widget.onBack),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Center(
                    child: Artwork(
                      key: const ValueKey('player-artwork'),
                      contentUri: track.contentUri,
                      cacheKey: artworkCacheKey(track.songId, track.modifiedAt),
                      size: artworkSize,
                      borderRadius: 20,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.title,
                        key: const ValueKey('player-title'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                          color: BloomColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        track.artist,
                        key: const ValueKey('player-artist'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          color: BloomColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Column(
                    children: [
                      Slider(
                        key: const ValueKey('player-slider'),
                        value: positionMs,
                        max: maxMs,
                        onChanged: durationMs > 0
                            ? (value) => setState(() => _dragValueMs = value)
                            : null,
                        onChangeEnd: (value) {
                          setState(() => _dragValueMs = null);
                          controller.seek(
                            Duration(milliseconds: value.round()),
                          );
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Row(
                          children: [
                            Text(
                              formatDuration(
                                Duration(milliseconds: positionMs.round()),
                              ),
                              key: const ValueKey('player-elapsed'),
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: BloomColors.textSecondary,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              formatDuration(state.duration),
                              key: const ValueKey('player-duration'),
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: BloomColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Text(
                          technical,
                          key: const ValueKey('player-technical'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: BloomColors.textSecondary,
                            letterSpacing: 0.1,
                          ),
                        ),
                      ),
                      if (state.errorMessage != null) ...[
                        const SizedBox(height: 6),
                        Center(
                          child: Text(
                            state.errorMessage!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFFB3261E),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      Row(
                        key: const ValueKey('player-controls'),
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _ModeButton(
                            key: const ValueKey('player-repeat'),
                            icon: state.repeatMode == PlaybackRepeatMode.one
                                ? LucideIcons.repeat1
                                : LucideIcons.repeat,
                            active: state.repeatMode != PlaybackRepeatMode.off,
                            tooltip: switch (state.repeatMode) {
                              PlaybackRepeatMode.off =>
                                'Repetición desactivada',
                              PlaybackRepeatMode.all => 'Repetir toda la cola',
                              PlaybackRepeatMode.one => 'Repetir una canción',
                            },
                            onPressed: controller.cycleRepeat,
                          ),
                          _ModeButton(
                            key: const ValueKey('player-previous'),
                            icon: LucideIcons.skipBack,
                            active: true,
                            tooltip: 'Anterior',
                            showIndicator: false,
                            size: 28,
                            onPressed: controller.previous,
                          ),
                          _PlayPauseButton(
                            playing: state.playing,
                            onPressed: controller.togglePlayPause,
                          ),
                          _ModeButton(
                            key: const ValueKey('player-next'),
                            icon: LucideIcons.skipForward,
                            active: state.hasNext,
                            tooltip: 'Siguiente',
                            showIndicator: false,
                            size: 28,
                            onPressed: state.hasNext ? controller.next : null,
                          ),
                          _ModeButton(
                            key: const ValueKey('player-shuffle'),
                            icon: LucideIcons.shuffle,
                            active: state.shuffleEnabled,
                            tooltip: state.shuffleEnabled
                                ? 'Desactivar aleatorio'
                                : 'Activar aleatorio',
                            onPressed: controller.toggleShuffle,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PlayerHeader extends StatelessWidget {
  const _PlayerHeader({required this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: IconButton(
              key: const ValueKey('player-back'),
              tooltip: 'Volver',
              onPressed: onBack ?? () => Navigator.of(context).maybePop(),
              padding: EdgeInsets.zero,
              alignment: Alignment.centerLeft,
              icon: const Icon(
                LucideIcons.chevronDown,
                size: 26,
                color: BloomColors.textPrimary,
              ),
            ),
          ),
          const Expanded(
            child: Center(
              child: Text(
                'REPRODUCIENDO',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.6,
                  color: BloomColors.textSecondary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({
    super.key,
    required this.icon,
    required this.active,
    required this.tooltip,
    required this.onPressed,
    this.showIndicator = true,
    this.size = 24,
  });

  final IconData icon;
  final bool active;
  final String tooltip;
  final Future<void> Function()? onPressed;
  final bool showIndicator;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = onPressed == null
        ? BloomColors.disabled
        : active
        ? BloomColors.textPrimary
        : BloomColors.textSecondary;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: tooltip,
          onPressed: onPressed == null ? null : () => onPressed!(),
          icon: Icon(icon, size: size, color: color),
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          padding: EdgeInsets.zero,
        ),
        if (showIndicator)
          Container(
            width: 4,
            height: 4,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              color: active && onPressed != null
                  ? BloomColors.textPrimary
                  : Colors.transparent,
              shape: BoxShape.circle,
            ),
          )
        else
          const SizedBox(height: 6),
      ],
    );
  }
}

class _PlayPauseButton extends StatelessWidget {
  const _PlayPauseButton({required this.playing, required this.onPressed});

  final bool playing;
  final Future<void> Function() onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: playing ? 'Pausar' : 'Reproducir',
      child: Material(
        color: BloomColors.textPrimary,
        shape: const CircleBorder(),
        child: InkWell(
          key: const ValueKey('player-play-pause'),
          customBorder: const CircleBorder(),
          onTap: () => onPressed(),
          child: SizedBox(
            width: 68,
            height: 68,
            child: Icon(
              playing ? LucideIcons.pause : LucideIcons.play,
              size: 30,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
