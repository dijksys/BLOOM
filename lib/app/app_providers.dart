import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/bloom_database.dart';
import '../features/home/data/drift_home_repository.dart';
import '../features/home/domain/home_repository.dart';
import '../features/music_library/data/drift_music_library_repository.dart';
import '../features/music_library/domain/audio_library_scanner.dart';
import '../features/music_library/domain/music_library_repository.dart';
import '../features/playlists/data/drift_playlist_repository.dart';
import '../features/playlists/domain/playlist_repository.dart';
import '../features/search/data/drift_search_repository.dart';
import '../features/search/domain/search_repository.dart';
import '../features/settings/data/drift_preferences_repository.dart';
import '../features/settings/domain/preferences_repository.dart';
import '../platform/android/audio_library/android_device_audio_library.dart';
import '../platform/android/audio_library/device_audio_library.dart';
import '../platform/android/bridge/media_channel.dart';
import '../platform/android/metadata/android_technical_metadata_reader.dart';
import '../platform/audio_technical_metadata_reader.dart';

/// Base de datos SQLite. Se sobrescribe en `main` (y en pruebas) con la
/// instancia real para controlar su ciclo de vida.
final databaseProvider = Provider<BloomDatabase>((ref) {
  throw StateError('databaseProvider debe sobrescribirse en el arranque');
});

final mediaChannelProvider = Provider<MediaChannel>((ref) => MediaChannel());

final androidDeviceAudioLibraryProvider = Provider<AndroidDeviceAudioLibrary>((
  ref,
) {
  return AndroidDeviceAudioLibrary(ref.watch(mediaChannelProvider));
});

final deviceAudioLibraryProvider = Provider<DeviceAudioLibrary>((ref) {
  return ref.watch(androidDeviceAudioLibraryProvider);
});

final artworkProvider = Provider<ArtworkProvider>((ref) {
  return ref.watch(androidDeviceAudioLibraryProvider);
});

final technicalMetadataReaderProvider = Provider<AudioTechnicalMetadataReader>((
  ref,
) {
  return AndroidAudioTechnicalMetadataReader(ref.watch(mediaChannelProvider));
});

final preferencesRepositoryProvider = Provider<PreferencesRepository>((ref) {
  return DriftPreferencesRepository(ref.watch(databaseProvider));
});

final musicLibraryRepositoryProvider = Provider<MusicLibraryRepository>((ref) {
  return DriftMusicLibraryRepository(ref.watch(databaseProvider));
});

final driftPlaylistRepositoryProvider = Provider<DriftPlaylistRepository>((
  ref,
) {
  return DriftPlaylistRepository(ref.watch(databaseProvider));
});

final playlistRepositoryProvider = Provider<PlaylistRepository>((ref) {
  return ref.watch(driftPlaylistRepositoryProvider);
});

final searchRepositoryProvider = Provider<SearchRepository>((ref) {
  return DriftSearchRepository(
    ref.watch(databaseProvider),
    ref.watch(driftPlaylistRepositoryProvider),
  );
});

final homeRepositoryProvider = Provider<HomeRepository>((ref) {
  return DriftHomeRepository(
    ref.watch(databaseProvider),
    ref.watch(driftPlaylistRepositoryProvider),
  );
});

final audioLibraryScannerProvider = Provider<AudioLibraryScanner>((ref) {
  return AudioLibraryScanner(
    deviceLibrary: ref.watch(deviceAudioLibraryProvider),
    repository: ref.watch(musicLibraryRepositoryProvider),
    metadataReader: ref.watch(technicalMetadataReaderProvider),
    preferences: ref.watch(preferencesRepositoryProvider),
  );
});
