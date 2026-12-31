import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_providers.dart';
import '../../../app/app_router.dart';
import '../../../app/app_theme.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/playlist_cover.dart';
import '../../../shared/widgets/song_tile.dart';
import '../../player/domain/playback_state.dart';
import '../../player/presentation/mini_player.dart';
import '../../player/presentation/playback_actions.dart';
import '../domain/playlist.dart';
import 'playlist_dialogs.dart';
import 'playlist_providers.dart';

enum _DetailAction { rename, delete }

/// Contenido de una playlist con reproducción en su orden y gestión de pistas.
class PlaylistDetailPage extends ConsumerWidget {
  const PlaylistDetailPage({super.key, required this.playlistId});

  final int playlistId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlists = ref.watch(playlistsProvider).value;
    final entriesAsync = ref.watch(playlistTracksProvider(playlistId));
    Playlist? playlist;
    for (final item in playlists ?? const <Playlist>[]) {
      if (item.id == playlistId) {
        playlist = item;
        break;
      }
    }
    final entries = entriesAsync.value ?? const <PlaylistTrackEntry>[];
    final hasAvailable = entries.any((entry) => entry.song.isAvailable);

    if (playlist == null) {
      return Scaffold(
        backgroundColor: BloomColors.background,
        body: SafeArea(
          child: Column(
            children: [
              _TopBar(title: 'Playlist'),
              Expanded(
                child: playlists == null
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: BloomColors.textPrimary,
                        ),
                      )
                    : const EmptyState(
                        icon: LucideIcons.listMusic,
                        title: 'Playlist no encontrada',
                        message: 'Es posible que se haya eliminado.',
                      ),
              ),
            ],
          ),
        ),
      );
    }

    final current = playlist;
    final repository = ref.read(playlistRepositoryProvider);

    return Scaffold(
      backgroundColor: BloomColors.background,
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(
              title: current.name,
              trailing: [
                IconButton(
                  key: const ValueKey('playlist-detail-pin'),
                  tooltip: current.isPinned
                      ? 'Dejar de fijar'
                      : 'Fijar playlist',
                  onPressed: () => togglePinPlaylistFlow(
                    context,
                    ref,
                    playlistId: current.id,
                    currentlyPinned: current.isPinned,
                  ),
                  icon: Icon(
                    current.isPinned ? LucideIcons.pin : LucideIcons.pinOff,
                    size: 20,
                    color: current.isPinned
                        ? BloomColors.textPrimary
                        : BloomColors.textSecondary,
                  ),
                ),
                PopupMenuButton<_DetailAction>(
                  tooltip: 'Opciones de la playlist',
                  icon: const Icon(
                    LucideIcons.moreVertical,
                    size: 20,
                    color: BloomColors.textPrimary,
                  ),
                  onSelected: (action) async {
                    if (action == _DetailAction.rename) {
                      await renamePlaylistFlow(
                        context,
                        ref,
                        playlistId: current.id,
                        currentName: current.name,
                      );
                    } else {
                      final deleted = await deletePlaylistFlow(
                        context,
                        ref,
                        playlistId: current.id,
                        playlistName: current.name,
                      );
                      if (deleted && context.mounted) {
                        Navigator.of(context).pop();
                      }
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: _DetailAction.rename,
                      child: Text('Editar nombre'),
                    ),
                    PopupMenuItem(
                      value: _DetailAction.delete,
                      child: Text('Eliminar playlist'),
                    ),
                  ],
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PlaylistCover(
                        playlist: current,
                        size: 96,
                        borderRadius: 18,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              trackCountLabel(current.trackCount),
                              style: const TextStyle(
                                fontSize: 13,
                                color: BloomColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            FilledButton.icon(
                              key: const ValueKey('playlist-play'),
                              onPressed: hasAvailable
                                  ? () => playPlaylist(
                                      context,
                                      ref,
                                      current.id,
                                      origin: PlaybackOrigin.playlist,
                                    )
                                  : null,
                              icon: const Icon(LucideIcons.play, size: 16),
                              label: const Text('Reproducir'),
                            ),
                            const SizedBox(height: 6),
                            TextButton.icon(
                              key: const ValueKey('playlist-add-songs'),
                              onPressed: () => Navigator.of(context).pushNamed(
                                AppRoutes.playlistAddSongs,
                                arguments: current.id,
                              ),
                              icon: const Icon(LucideIcons.plus, size: 16),
                              label: const Text('Añadir canciones'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Canciones',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: BloomColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (entriesAsync.hasValue && entries.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Column(
                        children: [
                          const Text(
                            'Esta playlist aún no tiene canciones.',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: BloomColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () => Navigator.of(context).pushNamed(
                              AppRoutes.playlistAddSongs,
                              arguments: current.id,
                            ),
                            child: const Text('Añadir canciones'),
                          ),
                        ],
                      ),
                    )
                  else
                    for (final entry in entries)
                      SongTile(
                        key: ValueKey('playlist-song-${entry.song.id}'),
                        song: entry.song,
                        subtitleOverride: entry.song.isAvailable
                            ? entry.song.artist
                            : '${entry.song.artist} · No disponible',
                        onTap: () => playPlaylist(
                          context,
                          ref,
                          current.id,
                          origin: PlaybackOrigin.playlist,
                          startSongId: entry.song.id,
                        ),
                        trailing: IconButton(
                          key: ValueKey('playlist-remove-${entry.song.id}'),
                          tooltip: 'Quitar de la playlist',
                          onPressed: () async {
                            try {
                              await repository.removeSong(
                                current.id,
                                entry.song.id,
                              );
                              if (context.mounted) {
                                showBloomMessage(
                                  context,
                                  '«${entry.song.title}» quitada de la playlist.',
                                );
                              }
                            } catch (_) {
                              if (context.mounted) {
                                showBloomMessage(
                                  context,
                                  'No se pudo quitar la canción.',
                                );
                              }
                            }
                          },
                          icon: const Icon(
                            LucideIcons.x,
                            size: 18,
                            color: BloomColors.textSecondary,
                          ),
                        ),
                      ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: MiniPlayer(),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.title, this.trailing = const []});

  final String title;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('back-button'),
            tooltip: 'Volver',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(
              LucideIcons.chevronLeft,
              size: 24,
              color: BloomColors.textPrimary,
            ),
          ),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: BloomColors.textPrimary,
              ),
            ),
          ),
          ...trailing,
        ],
      ),
    );
  }
}
