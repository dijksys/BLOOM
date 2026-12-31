import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_theme.dart';
import '../../../shared/widgets/song_tile.dart';
import '../../../shared/widgets/bloom_floating_navigation.dart';
import '../../player/domain/playback_state.dart';
import '../../player/presentation/playback_actions.dart';
import '../../player/presentation/player_providers.dart';
import 'library_controller.dart';
import 'library_empty_state.dart';
import 'library_providers.dart';

/// Biblioteca musical completa del dispositivo, en orden alfabético.
class MusicPage extends ConsumerWidget {
  const MusicPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final songsAsync = ref.watch(availableSongsProvider);
    final songs = songsAsync.value ?? const [];
    final library = ref.watch(libraryControllerProvider);
    final controller = ref.read(libraryControllerProvider.notifier);
    final hasTrack = ref.watch(hasTrackProvider);
    final bottomPadding = BloomFloatingNavigationMetrics.contentBottomPadding(
      context,
      hasMiniPlayer: hasTrack,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 10, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Música',
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(
                            fontSize: 30,
                            fontWeight: FontWeight.w700,
                            color: BloomColors.textPrimary,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${songs.length} canciones',
                      style: const TextStyle(
                        fontSize: 14,
                        color: BloomColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const ValueKey('music-refresh'),
                tooltip: 'Actualizar biblioteca',
                onPressed: library.scanning ? null : controller.rescan,
                icon: const Icon(
                  LucideIcons.refreshCw,
                  size: 20,
                  color: BloomColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        if (library.scanning)
          const LinearProgressIndicator(
            minHeight: 2,
            backgroundColor: BloomColors.border,
            color: BloomColors.textPrimary,
          ),
        Expanded(
          child: !songsAsync.hasValue
              ? const Center(
                  child: CircularProgressIndicator(
                    color: BloomColors.textPrimary,
                  ),
                )
              : songs.isEmpty
              ? ListView(
                  padding: EdgeInsets.only(bottom: bottomPadding),
                  children: [LibraryEmptyState(library: library)],
                )
              : ListView.builder(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPadding),
                  itemCount: songs.length,
                  itemBuilder: (context, index) {
                    final song = songs[index];
                    return SongTile(
                      key: ValueKey('music-song-${song.id}'),
                      song: song,
                      onTap: () => playSongs(
                        context,
                        ref,
                        songs,
                        index,
                        origin: PlaybackOrigin.music,
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
