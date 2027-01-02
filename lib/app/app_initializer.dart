import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

import '../database/bloom_database.dart';
import '../features/music_library/domain/music_library_repository.dart';
import '../features/player/data/bloom_audio_handler.dart';
import '../features/player/data/drift_playback_stats_recorder.dart';
import '../features/player/domain/playback_stats_recorder.dart';
import '../features/settings/domain/preferences_repository.dart';
import '../platform/android/audio_library/device_audio_library.dart';
import '../platform/android/widgets/bloom_player_widget_sync.dart';

/// Inicializa el servicio de reproducción en segundo plano (audio_service)
/// y devuelve el único handler/controlador de BLOOM.
Future<BloomAudioHandler> initializeAudioPlayback({
  required BloomDatabase database,
  required PreferencesRepository preferences,
  required MusicLibraryRepository songs,
  required ArtworkProvider artworkProvider,
  AudioPlayer? player,
  int? androidSdkInt,
}) async {
  final handler = BloomAudioHandler(
    player: player ?? AudioPlayer(),
    preferences: preferences,
    stats: DriftPlaybackStatsRecorder(database),
    trackLoader: RepositoryPlaybackTrackLoader(songs),
    artworkProvider: artworkProvider,
    androidSdkInt: androidSdkInt,
    widgetPublisher: HomeWidgetPlayerWidgetPublisher(),
  );

  return AudioService.init<BloomAudioHandler>(
    builder: () => handler,
    config: const AudioServiceConfig(
      // Icono pequeño monocromático propio (marca blanca de BLOOM); nunca el
      // icono de launcher ni el icono predeterminado de Flutter.
      androidNotificationIcon: 'drawable/ic_stat_bloom',
      androidNotificationChannelId: 'com.bloom.bloom.playback',
      androidNotificationChannelName: 'Reproducción',
      androidNotificationChannelDescription:
          'Controles de reproducción de BLOOM',
      androidNotificationOngoing: false,
      androidStopForegroundOnPause: false,
      fastForwardInterval: Duration(seconds: 10),
      rewindInterval: Duration(seconds: 10),
    ),
  );
}
