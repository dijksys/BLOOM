import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_providers.dart';
import '../domain/song.dart';

/// Todas las canciones disponibles, ordenadas alfabéticamente (título,
/// artista). Se carga desde SQLite; nunca se leen metadatos al reconstruir.
final availableSongsProvider = StreamProvider<List<Song>>((ref) {
  return ref.watch(musicLibraryRepositoryProvider).watchAvailableSongs();
});

final availableSongCountProvider = StreamProvider<int>((ref) {
  return ref.watch(musicLibraryRepositoryProvider).watchAvailableCount();
});
