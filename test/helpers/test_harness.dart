import 'package:bloom/app/app_providers.dart';
import 'package:bloom/app/bloom_app.dart';
import 'package:bloom/database/bloom_database.dart';
import 'package:bloom/features/music_library/domain/song.dart';
import 'package:bloom/features/player/presentation/player_providers.dart';
import 'package:bloom/platform/android/audio_library/device_audio_library.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

/// Canciones de prueba tal y como las devolvería MediaStore.
List<ScannedSong> sampleScannedSongs({int count = 10}) {
  return [
    for (var i = 1; i <= count; i++)
      ScannedSong(
        sourceId: '$i',
        contentUri: 'content://media/external/audio/media/$i',
        title: 'Pista ${i.toString().padLeft(2, '0')}',
        artist: 'Artista $i',
        album: 'Álbum $i',
        fileName: 'pista_$i.mp3',
        durationMs: 180000,
        mimeType: 'audio/mpeg',
        fileSize: 1000 + i,
        modifiedAt: 100,
      ),
  ];
}

class BloomHarness {
  BloomHarness(this.db, this.playback, this.device);

  final BloomDatabase db;
  final FakePlaybackController playback;
  final FakeDeviceAudioLibrary device;
}

/// Monta BLOOM completa con base de datos real en memoria, biblioteca del
/// dispositivo simulada y reproductor simulado, en tamaño de Moto G34.
Future<BloomHarness> pumpBloom(
  WidgetTester tester, {
  List<ScannedSong> songs = const [],
  AudioPermissionStatus permission = AudioPermissionStatus.granted,
}) async {
  tester.view.physicalSize = const Size(720, 1600);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final db = memoryDatabase();
  addTearDown(() async {
    // Desmonta la app y deja que Drift cancele sus consultas reactivas
    // (programa un Timer de duración cero al cerrar cada stream).
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });
  final playback = FakePlaybackController();
  final device = FakeDeviceAudioLibrary(permission: permission, songs: songs);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        playbackControllerProvider.overrideWithValue(playback),
        deviceAudioLibraryProvider.overrideWithValue(device),
        technicalMetadataReaderProvider.overrideWithValue(FakeMetadataReader()),
        artworkProvider.overrideWithValue(FakeArtworkProvider()),
      ],
      child: const BloomApp(),
    ),
  );
  await tester.pumpAndSettle();
  return BloomHarness(db, playback, device);
}

/// Avanza el reloj lo suficiente para el debounce de búsqueda y la UI.
Future<void> settleSearch(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
}
