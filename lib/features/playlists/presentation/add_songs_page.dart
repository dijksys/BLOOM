import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_providers.dart';
import '../../../app/app_theme.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/song_tile.dart';
import '../../music_library/presentation/library_providers.dart';
import '../../player/presentation/playback_actions.dart';
import 'playlist_providers.dart';

/// Selector de canciones para añadir a una playlist. Cada toque añade una.
class AddSongsPage extends ConsumerWidget {
  const AddSongsPage({super.key, required this.playlistId});

  final int playlistId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final songs = ref.watch(availableSongsProvider).value ?? const [];
    final tracks = ref.watch(playlistTracksProvider(playlistId)).value;
    final existingIds = {for (final entry in tracks ?? const []) entry.song.id};
    final repository = ref.read(playlistRepositoryProvider);

    return Scaffold(
      backgroundColor: BloomColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 20, 4),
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
                  const Expanded(
                    child: Text(
                      'Añadir canciones',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: BloomColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Toca una canción para añadirla a la playlist.',
                  style: TextStyle(
                    fontSize: 13,
                    color: BloomColors.textSecondary,
                  ),
                ),
              ),
            ),
            Expanded(
              child: songs.isEmpty
                  ? const EmptyState(
                      icon: LucideIcons.music2,
                      title: 'No hay canciones disponibles',
                      message:
                          'Explora tu biblioteca desde Inicio o Música '
                          'para indexar tu música.',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: songs.length,
                      itemBuilder: (context, index) {
                        final song = songs[index];
                        final alreadyAdded = existingIds.contains(song.id);
                        return SongTile(
                          key: ValueKey('add-song-${song.id}'),
                          song: song,
                          trailing: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Icon(
                              alreadyAdded
                                  ? LucideIcons.check
                                  : LucideIcons.plus,
                              size: 20,
                              color: alreadyAdded
                                  ? BloomColors.textPrimary
                                  : BloomColors.textSecondary,
                            ),
                          ),
                          onTap: alreadyAdded
                              ? null
                              : () async {
                                  try {
                                    await repository.addSongs(playlistId, [
                                      song.id,
                                    ]);
                                    if (context.mounted) {
                                      showBloomMessage(
                                        context,
                                        '«${song.title}» añadida a la playlist.',
                                      );
                                    }
                                  } catch (_) {
                                    if (context.mounted) {
                                      showBloomMessage(
                                        context,
                                        'No se pudo añadir la canción.',
                                      );
                                    }
                                  }
                                },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
