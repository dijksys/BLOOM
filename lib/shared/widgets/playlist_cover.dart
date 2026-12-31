import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/app_theme.dart';
import '../../features/music_library/domain/song.dart';
import '../../features/playlists/domain/playlist.dart';
import 'artwork.dart';

/// Portada compuesta de una playlist a partir de hasta cuatro canciones.
class PlaylistCover extends StatelessWidget {
  const PlaylistCover({
    super.key,
    required this.playlist,
    required this.size,
    this.borderRadius = 14,
  });

  final Playlist playlist;
  final double size;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final songs = playlist.coverSongs;
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: size,
        height: size,
        child: songs.isEmpty
            ? Container(
                color: BloomColors.subtle,
                alignment: Alignment.center,
                child: Icon(
                  LucideIcons.listMusic,
                  color: BloomColors.disabled,
                  size: size * 0.4,
                ),
              )
            : _composition(songs),
      ),
    );
  }

  Widget _artwork(int index) {
    if (index < 0 || index >= playlist.coverSongs.length) {
      return const ColoredBox(color: BloomColors.subtle);
    }
    final song = playlist.coverSongs[index];
    return Artwork(
      contentUri: song.contentUri,
      cacheKey: artworkCacheKey(song.id, song.modifiedAt),
      size: double.infinity,
      borderRadius: 0,
    );
  }

  Widget _composition(List<Song> songs) {
    const gap = 1.5;
    if (songs.length == 1) return _artwork(0);
    if (songs.length == 2) {
      return Row(
        children: [
          Expanded(child: _artwork(0)),
          const SizedBox(width: gap),
          Expanded(child: _artwork(1)),
        ],
      );
    }
    if (songs.length == 3) {
      return Row(
        children: [
          Expanded(child: _artwork(0)),
          const SizedBox(width: gap),
          Expanded(
            child: Column(
              children: [
                Expanded(child: _artwork(1)),
                const SizedBox(height: gap),
                Expanded(child: _artwork(2)),
              ],
            ),
          ),
        ],
      );
    }
    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              Expanded(child: _artwork(0)),
              const SizedBox(width: gap),
              Expanded(child: _artwork(1)),
            ],
          ),
        ),
        const SizedBox(height: gap),
        Expanded(
          child: Row(
            children: [
              Expanded(child: _artwork(2)),
              const SizedBox(width: gap),
              Expanded(child: _artwork(3)),
            ],
          ),
        ),
      ],
    );
  }
}
