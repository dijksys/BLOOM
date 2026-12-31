import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_providers.dart';
import '../../music_library/domain/song.dart';
import '../domain/playback_state.dart';
import 'player_providers.dart';

void showBloomMessage(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Reproduce una lista de canciones disponibles desde [index].
Future<void> playSongs(
  BuildContext context,
  WidgetRef ref,
  List<Song> songs,
  int index, {
  required PlaybackOrigin origin,
  int? playlistId,
}) async {
  final selected = index >= 0 && index < songs.length ? songs[index] : null;
  if (selected == null) return;
  if (!selected.isAvailable) {
    showBloomMessage(context, 'Esta canción no está disponible ahora mismo.');
    return;
  }
  final available = songs.where((song) => song.isAvailable).toList();
  final start = available.indexWhere((song) => song.id == selected.id);
  if (start < 0) {
    showBloomMessage(context, 'Esta canción no está disponible ahora mismo.');
    return;
  }
  await ref
      .read(playbackControllerProvider)
      .playQueue(
        [for (final song in available) PlaybackTrack.fromSong(song)],
        startIndex: start,
        origin: origin,
        playlistId: playlistId,
      );
}

/// Reproduce la biblioteca completa empezando por [song].
Future<void> playSongFromLibrary(
  BuildContext context,
  WidgetRef ref,
  Song song, {
  required PlaybackOrigin origin,
}) async {
  final all = await ref
      .read(musicLibraryRepositoryProvider)
      .getAvailableSongs();
  final index = all.indexWhere((item) => item.id == song.id);
  if (index < 0) {
    if (context.mounted) {
      showBloomMessage(context, 'Esta canción no está disponible ahora mismo.');
    }
    return;
  }
  if (!context.mounted) return;
  await playSongs(context, ref, all, index, origin: origin);
}

/// Reproduce una playlist en el orden definido por el usuario.
Future<void> playPlaylist(
  BuildContext context,
  WidgetRef ref,
  int playlistId, {
  required PlaybackOrigin origin,
  int startSongId = -1,
}) async {
  final entries = await ref
      .read(playlistRepositoryProvider)
      .getTracks(playlistId);
  final available = [
    for (final entry in entries)
      if (entry.song.isAvailable) entry.song,
  ];
  if (available.isEmpty) {
    if (context.mounted) {
      showBloomMessage(
        context,
        'Esta playlist no tiene canciones disponibles.',
      );
    }
    return;
  }
  var start = 0;
  if (startSongId >= 0) {
    final found = available.indexWhere((song) => song.id == startSongId);
    if (found < 0) {
      if (context.mounted) {
        showBloomMessage(
          context,
          'Esta canción no está disponible ahora mismo.',
        );
      }
      return;
    }
    start = found;
  }
  await ref
      .read(playbackControllerProvider)
      .playQueue(
        [for (final song in available) PlaybackTrack.fromSong(song)],
        startIndex: start,
        origin: origin,
        playlistId: playlistId,
      );
}
