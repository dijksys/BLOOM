import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'app/app_initializer.dart';
import 'app/app_providers.dart';
import 'app/bloom_app.dart';
import 'database/bloom_database.dart';
import 'features/music_library/data/drift_music_library_repository.dart';
import 'features/player/presentation/player_providers.dart';
import 'features/settings/data/drift_preferences_repository.dart';
import 'platform/android/audio_library/android_device_audio_library.dart';
import 'platform/android/bridge/media_channel.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LucideIcons.forceCompileTimeTreeShaking();

  final database = BloomDatabase.defaults();
  final preferences = DriftPreferencesRepository(database);
  final songs = DriftMusicLibraryRepository(database);
  final mediaChannel = MediaChannel();
  final artwork = AndroidDeviceAudioLibrary(mediaChannel);
  int? androidSdkInt;
  try {
    androidSdkInt = await mediaChannel.androidSdkInt();
  } catch (_) {
    androidSdkInt = null;
  }

  final playback = await initializeAudioPlayback(
    database: database,
    preferences: preferences,
    songs: songs,
    artworkProvider: artwork,
    androidSdkInt: androidSdkInt,
  );
  try {
    await playback.initialize();
  } catch (_) {
    // La app sigue funcionando aunque no se pueda restaurar la última sesión.
  }

  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(database),
        playbackControllerProvider.overrideWithValue(playback),
      ],
      child: const BloomApp(),
    ),
  );
}
