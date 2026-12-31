import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_router.dart';
import '../../../app/app_theme.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/bloom_floating_navigation.dart';
import '../../../shared/widgets/playlist_cover.dart';
import '../../player/presentation/player_providers.dart';
import '../domain/playlist.dart';
import 'playlist_dialogs.dart';
import 'playlist_providers.dart';

enum _PlaylistAction { pin, unpin, rename, delete }

/// Listado de playlists: fijadas primero y luego por última modificación.
class PlaylistsPage extends ConsumerWidget {
  const PlaylistsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlists = ref.watch(playlistsProvider).value ?? const <Playlist>[];
    final hasTrack = ref.watch(hasTrackProvider);
    final bottomPadding = BloomFloatingNavigationMetrics.contentBottomPadding(
      context,
      hasMiniPlayer: hasTrack,
    );

    Future<void> handleAction(_PlaylistAction action, Playlist playlist) async {
      switch (action) {
        case _PlaylistAction.pin:
          await togglePinPlaylistFlow(
            context,
            ref,
            playlistId: playlist.id,
            currentlyPinned: false,
          );
        case _PlaylistAction.unpin:
          await togglePinPlaylistFlow(
            context,
            ref,
            playlistId: playlist.id,
            currentlyPinned: true,
          );
        case _PlaylistAction.rename:
          await renamePlaylistFlow(
            context,
            ref,
            playlistId: playlist.id,
            currentName: playlist.name,
          );
        case _PlaylistAction.delete:
          await deletePlaylistFlow(
            context,
            ref,
            playlistId: playlist.id,
            playlistName: playlist.name,
          );
      }
    }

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
                      'Playlists',
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(
                            fontSize: 30,
                            fontWeight: FontWeight.w700,
                            color: BloomColors.textPrimary,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      playlistCountLabel(playlists.length),
                      style: const TextStyle(
                        fontSize: 14,
                        color: BloomColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const ValueKey('playlists-add'),
                tooltip: 'Crear playlist',
                onPressed: () => createPlaylistFlow(context, ref),
                icon: const Icon(
                  LucideIcons.plus,
                  size: 22,
                  color: BloomColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: playlists.isEmpty
              ? Builder(
                  builder: (context) => ListView(
                    padding: EdgeInsets.only(bottom: bottomPadding),
                    children: [
                      EmptyState(
                        icon: LucideIcons.listMusic,
                        title: 'Sin playlists',
                        message:
                            'Crea una playlist para organizar tu música '
                            'por estados de ánimo, momentos o álbumes.',
                        actionLabel: 'Crear playlist',
                        onAction: () => createPlaylistFlow(context, ref),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: EdgeInsets.fromLTRB(16, 4, 8, bottomPadding),
                  itemCount: playlists.length,
                  itemBuilder: (context, index) {
                    final playlist = playlists[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: InkWell(
                        key: ValueKey('playlist-item-${playlist.id}'),
                        borderRadius: BorderRadius.circular(16),
                        onTap: () {
                          Navigator.of(context).pushNamed(
                            AppRoutes.playlist,
                            arguments: playlist.id,
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 6,
                            horizontal: 4,
                          ),
                          child: Row(
                            children: [
                              PlaylistCover(
                                playlist: playlist,
                                size: 64,
                                borderRadius: 15,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        if (playlist.isPinned) ...[
                                          const Icon(
                                            LucideIcons.pin,
                                            size: 14,
                                            color: BloomColors.textPrimary,
                                          ),
                                          const SizedBox(width: 5),
                                        ],
                                        Expanded(
                                          child: Text(
                                            playlist.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600,
                                              color: BloomColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      playlist.isPinned
                                          ? '${trackCountLabel(playlist.trackCount)} · Fijada'
                                          : trackCountLabel(
                                              playlist.trackCount,
                                            ),
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: BloomColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuButton<_PlaylistAction>(
                                key: ValueKey('playlist-menu-${playlist.id}'),
                                tooltip: 'Opciones de la playlist',
                                icon: const Icon(
                                  LucideIcons.moreVertical,
                                  size: 20,
                                  color: BloomColors.textSecondary,
                                ),
                                onSelected: (action) =>
                                    handleAction(action, playlist),
                                itemBuilder: (context) => [
                                  PopupMenuItem(
                                    value: playlist.isPinned
                                        ? _PlaylistAction.unpin
                                        : _PlaylistAction.pin,
                                    child: Text(
                                      playlist.isPinned
                                          ? 'Dejar de fijar'
                                          : 'Fijar playlist',
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: _PlaylistAction.rename,
                                    child: Text('Editar nombre'),
                                  ),
                                  const PopupMenuItem(
                                    value: _PlaylistAction.delete,
                                    child: Text('Eliminar playlist'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
