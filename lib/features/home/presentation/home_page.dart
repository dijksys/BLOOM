import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_tabs.dart';
import '../../../app/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../shared/widgets/artwork.dart';
import '../../../shared/widgets/bloom_floating_navigation.dart';
import '../../../shared/widgets/playlist_cover.dart';
import '../../../shared/widgets/song_tile.dart';
import '../../music_library/presentation/library_controller.dart';
import '../../music_library/domain/song.dart';
import '../../music_library/presentation/library_empty_state.dart';
import '../../playlists/domain/playlist.dart';
import '../../player/domain/playback_state.dart';
import '../../player/presentation/playback_actions.dart';
import '../../player/presentation/player_providers.dart';
import '../domain/home_repository.dart';
import 'home_providers.dart';

/// Pantalla de Inicio: resumen real de la biblioteca, más escuchadas y
/// las ocho primeras canciones.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(homeOverviewProvider).value;
    final topItems = ref.watch(topPlayedProvider).value ?? const <TopItem>[];
    final songs = ref.watch(homeSongsProvider).value ?? const [];
    final library = ref.watch(libraryControllerProvider);
    final hasTrack = ref.watch(hasTrackProvider);
    final bottomPadding = BloomFloatingNavigationMetrics.contentBottomPadding(
      context,
      hasMiniPlayer: hasTrack,
    );

    return ListView(
      padding: EdgeInsets.fromLTRB(20, 20, 20, bottomPadding),
      children: [
        Text(
          'Inicio',
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            fontSize: 30,
            fontWeight: FontWeight.w700,
            color: BloomColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${overview?.songCount ?? 0} canciones · '
          '${playlistCountLabel(overview?.playlistCount ?? 0)}',
          style: const TextStyle(
            fontSize: 14,
            color: BloomColors.textSecondary,
          ),
        ),
        if (library.scanning) ...[
          const SizedBox(height: 14),
          const LinearProgressIndicator(
            minHeight: 2,
            backgroundColor: BloomColors.border,
            color: BloomColors.textPrimary,
          ),
        ],
        const SizedBox(height: 20),
        if (songs.isEmpty)
          LibraryEmptyState(library: library)
        else ...[
          const _SectionTitle(title: 'Más escuchadas'),
          const SizedBox(height: 12),
          if (topItems.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Aún no hay reproducciones registradas. Escucha al menos '
                '30 segundos de una canción para verla aquí.',
                style: TextStyle(
                  fontSize: 13,
                  color: BloomColors.textSecondary,
                  height: 1.4,
                ),
              ),
            )
          else
            _TopPlayedGrid(items: topItems),
          const SizedBox(height: 24),
          Row(
            children: [
              const Expanded(child: _SectionTitle(title: 'Mis canciones')),
              TextButton(
                key: const ValueKey('home-see-more'),
                onPressed: () =>
                    ref.read(selectedTabProvider.notifier).select(1),
                child: const Text('Ver más'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (final song in songs)
            SongTile(
              song: song,
              onTap: () => playSongFromLibrary(
                context,
                ref,
                song,
                origin: PlaybackOrigin.home,
              ),
            ),
        ],
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: BloomColors.textPrimary,
      ),
    );
  }
}

class _TopPlayedGrid extends ConsumerWidget {
  const _TopPlayedGrid({required this.items});

  final List<TopItem> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 16.0;
        final tileWidth = (constraints.maxWidth - spacing) / 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: math.min(items.length, AppConstants.topPlayedLimit),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 18,
            crossAxisSpacing: spacing,
            mainAxisExtent: tileWidth + 50,
          ),
          itemBuilder: (context, index) =>
              _TopPlayedTile(item: items[index], size: tileWidth),
        );
      },
    );
  }
}

class _TopPlayedTile extends ConsumerWidget {
  const _TopPlayedTile({required this.item, required this.size});

  final TopItem item;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (String title, String subtitle, Widget cover) = switch (item) {
      TopSongItem(:final song) => (
        song.title,
        song.artist,
        Artwork(
          contentUri: song.contentUri,
          cacheKey: artworkCacheKey(song.id, song.modifiedAt),
          size: size,
          borderRadius: 16,
        ),
      ),
      TopPlaylistItem(:final playlist) => (
        playlist.name,
        trackCountLabel(playlist.trackCount),
        PlaylistCover(playlist: playlist, size: size, borderRadius: 16),
      ),
    };

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _play(context, ref),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          cover,
          const SizedBox(height: 9),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: BloomColors.textPrimary,
              height: 1.2,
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
    );
  }

  Future<void> _play(BuildContext context, WidgetRef ref) async {
    final currentItem = item;
    if (currentItem is TopPlaylistItem) {
      await playPlaylist(
        context,
        ref,
        currentItem.playlist.id,
        origin: PlaybackOrigin.home,
      );
      return;
    }
    if (currentItem is TopSongItem) {
      final topSongs = [
        for (final candidate
            in (ref.read(topPlayedProvider).value ?? const <TopItem>[]))
          if (candidate is TopSongItem) candidate.song,
      ];
      final index = topSongs.indexWhere(
        (song) => song.id == currentItem.song.id,
      );
      if (index < 0) return;
      await playSongs(
        context,
        ref,
        topSongs,
        index,
        origin: PlaybackOrigin.home,
      );
    }
  }
}
