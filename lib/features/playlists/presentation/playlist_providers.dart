import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_providers.dart';
import '../domain/playlist.dart';

final playlistsProvider = StreamProvider<List<Playlist>>((ref) {
  return ref.watch(playlistRepositoryProvider).watchPlaylists();
});

final playlistTracksProvider =
    StreamProvider.family<List<PlaylistTrackEntry>, int>((ref, playlistId) {
      return ref.watch(playlistRepositoryProvider).watchTracks(playlistId);
    });
