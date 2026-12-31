import 'package:bloom/features/playlists/data/drift_playlist_repository.dart';
import 'package:bloom/features/search/data/drift_search_repository.dart';
import 'package:bloom/features/player/domain/playback_state.dart';
import 'package:bloom/platform/android/audio_library/device_audio_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_harness.dart';

void main() {
  testWidgets('búsqueda con debounce, resultados, historial y reproducción', (
    tester,
  ) async {
    final harness = await pumpBloom(
      tester,
      songs: sampleScannedSongs(count: 5),
    );
    final songs = await harness.db.songsDao.getAvailableSongs();
    final repo = DriftPlaylistRepository(harness.db);
    final playlistId = await repo.createPlaylist('Pistas favoritas');
    await repo.addSongs(playlistId, [songs[2].id, songs[3].id]);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('nav-search')));
    await tester.pumpAndSettle();
    expect(find.text('Busca en tu música'), findsOneWidget);

    // Escribir rápido: solo la consulta final dispara búsqueda tras el debounce.
    await tester.enterText(find.byKey(const ValueKey('search-field')), 'pis');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byKey(const ValueKey('search-field')), 'pista');
    await tester.pump(const Duration(milliseconds: 100));
    // Aún no ha pasado el debounce: no hay historial guardado.
    expect(await harness.db.searchDao.getRecent(), isEmpty);
    await settleSearch(tester);

    expect(find.text('Canciones'), findsOneWidget);
    expect(find.text('Playlists'), findsOneWidget);
    for (final song in songs) {
      expect(find.byKey(ValueKey('search-song-${song.id}')), findsOneWidget);
    }
    expect(find.text('Pistas favoritas'), findsOneWidget);
    expect(find.text('2 canciones'), findsOneWidget);

    final history = await harness.db.searchDao.getRecent();
    expect(history.map((h) => h.query).toList(), ['pista']);

    // Reproducir una canción de los resultados usa la lista de resultados.
    await tester.tap(find.byKey(ValueKey('search-song-${songs[1].id}')));
    await tester.pumpAndSettle();
    expect(harness.playback.lastOrigin, PlaybackOrigin.search);
    expect(harness.playback.lastStartIndex, 1);
    expect(harness.playback.lastQueue, hasLength(5));
    expect(harness.playback.lastQueue![1].title, 'Pista 02');

    // Reproducir la playlist desde su botón de play.
    await tester.tap(find.byKey(ValueKey('search-playlist-play-$playlistId')));
    await tester.pumpAndSettle();
    expect(harness.playback.lastOrigin, PlaybackOrigin.search);
    expect(harness.playback.lastPlaylistId, playlistId);
    expect(harness.playback.lastQueue!.map((t) => t.title).toList(), [
      'Pista 03',
      'Pista 04',
    ]);

    // Abrir la playlist desde su fila.
    await tester.tap(find.byKey(ValueKey('search-playlist-$playlistId')));
    await tester.pumpAndSettle();
    expect(find.text('Pistas favoritas'), findsOneWidget);
    expect(find.text('Añadir canciones'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('back-button')));
    await tester.pumpAndSettle();

    // Limpiar la consulta muestra las búsquedas recientes.
    await tester.tap(find.byKey(const ValueKey('search-clear')));
    await tester.pumpAndSettle();
    expect(find.text('Búsquedas recientes'), findsOneWidget);
    expect(find.text('pista'), findsOneWidget);

    // Recuperar y ejecutar una búsqueda reciente (sin duplicarla).
    await tester.tap(
      find.byKey(ValueKey('search-history-${history.first.id}')),
    );
    await tester.pumpAndSettle();
    await settleSearch(tester);
    expect(find.text('Canciones'), findsOneWidget);
    expect(find.text('pista'), findsWidgets);
    expect(
      (await harness.db.searchDao.getRecent()).map((h) => h.query).toList(),
      ['pista'],
    );

    // Eliminar una entrada del historial.
    await tester.tap(find.byKey(const ValueKey('search-clear')));
    await tester.pumpAndSettle();
    final currentHistory = await harness.db.searchDao.getRecent();
    await tester.tap(
      find.byKey(ValueKey('search-history-remove-${currentHistory.first.id}')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Busca en tu música'), findsOneWidget);
    expect(await harness.db.searchDao.getRecent(), isEmpty);
  });

  testWidgets('búsqueda sin resultados muestra estado vacío', (tester) async {
    await pumpBloom(tester, songs: sampleScannedSongs(count: 3));
    await tester.tap(find.byKey(const ValueKey('nav-search')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('search-field')),
      'zzzz-no-existe',
    );
    await settleSearch(tester);
    expect(find.text('Sin resultados'), findsOneWidget);
    expect(find.textContaining('zzzz-no-existe'), findsWidgets);
  });

  testWidgets(
    'con el teclado abierto se libera la barra inferior sin desbordes',
    (tester) async {
      await pumpBloom(tester, songs: sampleScannedSongs(count: 3));
      await tester.tap(find.byKey(const ValueKey('nav-search')));
      await tester.pumpAndSettle();

      // Simula el teclado del sistema (640 px físicos = 320 lógicos).
      tester.view.viewInsets = const FakeViewPadding(bottom: 640);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('nav-home')), findsNothing);
      expect(find.byKey(const ValueKey('mini-player')), findsNothing);

      await tester.enterText(find.byKey(const ValueKey('search-field')), 'zzz');
      await settleSearch(tester);
      expect(find.text('Sin resultados'), findsOneWidget);
      expect(tester.takeException(), isNull);

      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('nav-home')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ajustes: permiso, reescaneo, repetición, aleatorio e historial',
    (tester) async {
      final harness = await pumpBloom(
        tester,
        songs: sampleScannedSongs(count: 3),
      );
      final searchRepo = DriftSearchRepository(
        harness.db,
        DriftPlaylistRepository(harness.db),
      );
      await searchRepo.saveSearch('jazz');
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('nav-settings')));
      await tester.pumpAndSettle();

      expect(find.text('Concedido'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('Desactivada'), findsOneWidget);
      expect(find.textContaining('1 búsqueda'), findsOneWidget);
      expect(harness.device.scans, 1);

      // Repetición conectada al reproductor real (simulado).
      await tester.tap(find.byKey(const ValueKey('settings-repeat')));
      await tester.pumpAndSettle();
      expect(harness.playback.state.repeatMode, PlaybackRepeatMode.all);
      expect(find.text('Toda la cola'), findsOneWidget);
      // Continúa en otra pantalla: el estado es compartido.
      await tester.tap(find.byKey(const ValueKey('nav-home')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nav-settings')));
      await tester.pumpAndSettle();
      expect(find.text('Toda la cola'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('settings-repeat')));
      await tester.pumpAndSettle();
      expect(harness.playback.state.repeatMode, PlaybackRepeatMode.one);
      expect(find.text('Una canción'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('settings-repeat')));
      await tester.pumpAndSettle();
      expect(harness.playback.state.repeatMode, PlaybackRepeatMode.off);

      // Aleatorio.
      await tester.ensureVisible(
        find.byKey(const ValueKey('settings-shuffle')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings-shuffle')));
      await tester.pumpAndSettle();
      expect(harness.playback.state.shuffleEnabled, isTrue);

      // Historial: limpiar no borra canciones ni playlists.
      await tester.ensureVisible(
        find.byKey(const ValueKey('settings-clear-history')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings-clear-history')));
      await tester.pumpAndSettle();
      expect(find.text('¿Limpiar historial de búsquedas?'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('settings-clear-history-confirm')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sin búsquedas'), findsOneWidget);
      expect(await harness.db.searchDao.getRecent(), isEmpty);
      expect(await harness.db.songsDao.countAvailable(), 3);

      // Explorar nuevamente vuelve a escanear MediaStore.
      await tester.ensureVisible(find.byKey(const ValueKey('settings-rescan')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings-rescan')));
      await tester.pumpAndSettle();
      expect(harness.device.scans, 2);
      expect(await harness.db.songsDao.countAvailable(), 3);

      // Información de la aplicación al final de la pantalla.
      final settingsScroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('BLOOM'),
        160,
        scrollable: settingsScroll,
      );
      await tester.pumpAndSettle();
      expect(find.text('BLOOM'), findsOneWidget);
      expect(find.textContaining('Versión'), findsOneWidget);
      expect(find.byType(Image), findsWidgets);
    },
  );

  testWidgets('ajustes con permiso denegado permiten solicitarlo', (
    tester,
  ) async {
    final harness = await pumpBloom(
      tester,
      permission: AudioPermissionStatus.denied,
    );
    await tester.tap(find.byKey(const ValueKey('nav-settings')));
    await tester.pumpAndSettle();
    expect(find.text('No concedido'), findsOneWidget);

    harness.device.permission = AudioPermissionStatus.granted;
    harness.device.songs = sampleScannedSongs(count: 2);
    await tester.ensureVisible(
      find.byKey(const ValueKey('settings-permission')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-permission')));
    await tester.pumpAndSettle();
    expect(find.text('Concedido'), findsOneWidget);
    expect(harness.device.scans, 1);
  });
}
