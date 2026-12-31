import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/app_theme.dart';
import '../../features/music_library/domain/song.dart';
import '../../features/player/presentation/player_providers.dart';
import 'artwork.dart';

/// Fila de canción reutilizable en Inicio, Música, búsqueda y playlists.
///
/// Escucha solo los indicadores de reproducción (id actual y play/pausa),
/// no la posición, para no reconstruirse en cada tick del motor.
class SongTile extends ConsumerWidget {
  const SongTile({
    super.key,
    required this.song,
    required this.onTap,
    this.trailing,
    this.subtitleOverride,
    this.artworkSize = 48,
  });

  final Song song;
  final VoidCallback? onTap;
  final Widget? trailing;
  final String? subtitleOverride;
  final double artworkSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isCurrent = ref.watch(currentSongIdProvider) == song.id;
    final isPlaying = ref.watch(isPlayingProvider);
    final subtitle =
        subtitleOverride ??
        (song.isAvailable ? song.artist : '${song.artist} · No disponible');
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
        child: Row(
          children: [
            Artwork(
              contentUri: song.contentUri,
              cacheKey: artworkCacheKey(song.id, song.modifiedAt),
              size: artworkSize,
              borderRadius: 11,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                      color: song.isAvailable
                          ? BloomColors.textPrimary
                          : BloomColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: BloomColors.textSecondary,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing ??
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Icon(
                    isCurrent && isPlaying
                        ? LucideIcons.pause
                        : LucideIcons.play,
                    size: 18,
                    color: isCurrent
                        ? BloomColors.textPrimary
                        : BloomColors.textSecondary,
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
