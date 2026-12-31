import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/playback_state.dart';

/// Controlador único de reproducción. Se sobrescribe en `main` con el
/// `BloomAudioHandler` real y en pruebas con un reproductor simulado.
final playbackControllerProvider = Provider<PlaybackController>((ref) {
  throw StateError('playbackControllerProvider debe sobrescribirse');
});

/// Estado compartido del reproductor para toda la interfaz.
class PlaybackNotifier extends Notifier<PlaybackState> {
  @override
  PlaybackState build() {
    final controller = ref.watch(playbackControllerProvider);
    final subscription = controller.stateStream.listen((next) {
      state = next;
    });
    ref.onDispose(subscription.cancel);
    return controller.state;
  }
}

final playbackStateProvider = NotifierProvider<PlaybackNotifier, PlaybackState>(
  PlaybackNotifier.new,
);

/// Selectores ligeros para evitar reconstruir listas en cada tick de posición.
final currentSongIdProvider = Provider<int?>((ref) {
  return ref.watch(
    playbackStateProvider.select((state) => state.currentTrack?.songId),
  );
});

final isPlayingProvider = Provider<bool>((ref) {
  return ref.watch(playbackStateProvider.select((state) => state.playing));
});

/// Indica si hay una pista seleccionada (para el MiniPlayer y los márgenes
/// inferiores de las pantallas).
final hasTrackProvider = Provider<bool>((ref) {
  return ref.watch(playbackStateProvider.select((state) => state.hasTrack));
});
