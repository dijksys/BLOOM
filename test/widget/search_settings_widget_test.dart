import 'dart:async';

import 'package:bloom/app/app_theme.dart';
import 'package:bloom/features/music_library/domain/song.dart';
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
    'ajustes: permiso, reescaneo, historial e información de Acerca de',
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

      // Biblioteca musical: permiso, estado y canciones indexadas.
      expect(find.text('Biblioteca musical'), findsOneWidget);
      expect(find.text('Concedido'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('Canciones indexadas'), findsOneWidget);
      expect(find.text('Última actualización'), findsOneWidget);
      expect(harness.device.scans, 1);

      // La sección Reproducción ya no existe en Ajustes.
      expect(find.text('Reproducción'), findsNothing);
      expect(find.text('Repetición'), findsNothing);
      expect(find.text('Reproducción aleatoria'), findsNothing);
      expect(find.byKey(const ValueKey('settings-repeat')), findsNothing);
      expect(find.byKey(const ValueKey('settings-shuffle')), findsNothing);
      expect(find.byType(Switch), findsNothing);
      // Los controles siguen viviendo en el reproductor, no en Ajustes.
      expect(harness.playback.state.repeatMode, PlaybackRepeatMode.off);
      expect(harness.playback.state.shuffleEnabled, isFalse);
      expect(harness.playback.calls, isNot(contains('cycleRepeat')));
      expect(
        harness.playback.calls.where((call) => call.startsWith('setShuffle')),
        isEmpty,
      );

      // Historial: cantidad y limpieza sin borrar canciones ni playlists.
      expect(find.text('Historial'), findsOneWidget);
      expect(find.textContaining('1 búsqueda'), findsOneWidget);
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

      // Acerca de: logo, nombre, versión y descripción.
      final settingsScroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('BLOOM'),
        160,
        scrollable: settingsScroll,
      );
      await tester.pumpAndSettle();
      expect(find.text('Acerca de'), findsOneWidget);
      expect(find.text('Aplicación'), findsNothing);
      expect(find.text('BLOOM'), findsOneWidget);
      expect(find.textContaining('Versión'), findsOneWidget);
      expect(
        find.textContaining('Reproductor de música local'),
        findsOneWidget,
      );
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

  testWidgets('ajustes: tres tarjetas redondeadas con encabezados externos', (
    tester,
  ) async {
    final harness = await pumpBloom(
      tester,
      songs: sampleScannedSongs(count: 3),
    );
    final repo = DriftPlaylistRepository(harness.db);
    await repo.createPlaylist('Favoritas');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('nav-settings')));
    await tester.pumpAndSettle();

    const sections = [
      (
        'settings-section-library',
        'settings-title-library',
        'Biblioteca musical',
      ),
      ('settings-section-history', 'settings-title-history', 'Historial'),
      ('settings-section-app', 'settings-title-about', 'Acerca de'),
    ];
    for (final (key, titleKey, title) in sections) {
      final card = find.byKey(ValueKey(key));
      final header = find.byKey(ValueKey(titleKey));
      expect(card, findsOneWidget, reason: key);
      expect(header, findsOneWidget, reason: titleKey);
      // El encabezado está fuera de la tarjeta y no se duplica dentro.
      expect(
        find.descendant(of: header, matching: find.text(title)),
        findsOneWidget,
        reason: '$title en $titleKey',
      );
      expect(
        find.descendant(of: card, matching: find.text(title)),
        findsNothing,
        reason: '$title fuera de $key',
      );
      expect(find.text(title), findsOneWidget, reason: 'sin duplicar $title');
      final headerRect = tester.getRect(header);
      final cardRect = tester.getRect(card);
      expect(
        headerRect.bottom,
        lessThanOrEqualTo(cardRect.top),
        reason: '$title encima de $key',
      );
      expect(
        headerRect.left,
        closeTo(cardRect.left + 16, 0.5),
        reason: '$title alineado con el contenido de $key',
      );
      expect(
        headerRect.right,
        lessThanOrEqualTo(cardRect.right - 16 + 0.5),
        reason: '$title dentro de $key',
      );

      final container = find
          .descendant(of: card, matching: find.byType(Container))
          .first;
      final containerWidget = tester.widget<Container>(container);
      final decoration = containerWidget.decoration! as BoxDecoration;
      final foreground = containerWidget.foregroundDecoration! as BoxDecoration;
      expect(decoration.color, BloomColors.subtle, reason: key);
      expect(decoration.borderRadius, BorderRadius.circular(20), reason: key);
      expect(foreground.borderRadius, BorderRadius.circular(20), reason: key);
      final border = foreground.border! as Border;
      expect(border.top.color, BloomColors.border, reason: key);
      expect(border.top.width, 1, reason: key);
      expect(decoration.boxShadow, isNull, reason: key);
      expect(foreground.boxShadow, isNull, reason: key);

      final clip = find
          .descendant(of: card, matching: find.byType(ClipRRect))
          .first;
      expect(
        tester.widget<ClipRRect>(clip).borderRadius,
        BorderRadius.circular(20),
        reason: '$key recorta el ripple',
      );
      expect(
        find.descendant(
          of: card,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Padding &&
                widget.padding == const EdgeInsets.fromLTRB(16, 14, 16, 14),
          ),
        ),
        findsOneWidget,
        reason: key,
      );
    }
    expect(find.text('Aplicación'), findsNothing);

    // Etiquetas alineadas al padding interior de cada tarjeta.
    final libraryCard = find.byKey(const ValueKey('settings-section-library'));
    final historyCard = find.byKey(const ValueKey('settings-section-history'));
    final libraryRect = tester.getRect(libraryCard);
    final historyRect = tester.getRect(historyCard);
    const libraryLabels = [
      'Permiso de audio',
      'Explorar nuevamente',
      'Última actualización',
      'Canciones indexadas',
    ];
    for (final label in libraryLabels) {
      final labelFinder = find.descendant(
        of: libraryCard,
        matching: find.text(label),
      );
      expect(labelFinder, findsOneWidget, reason: label);
      final labelWidget = tester.widget<Text>(labelFinder);
      expect(labelWidget.textAlign, TextAlign.left, reason: label);
      expect(labelWidget.maxLines, 2, reason: label);
      expect(
        tester.getRect(labelFinder).left,
        closeTo(libraryRect.left + 16, 0.5),
        reason: label,
      );
    }
    final historyLabel = find.descendant(
      of: historyCard,
      matching: find.text('Limpiar historial de búsquedas'),
    );
    expect(historyLabel, findsOneWidget);
    expect(
      tester.getRect(historyLabel).left,
      closeTo(historyRect.left + 16, 0.5),
    );

    // Todos los valores comparten la misma columna derecha.
    Finder rowValue(String rowKey) => find
        .descendant(
          of: find.byKey(ValueKey(rowKey)),
          matching: find.byType(Text),
        )
        .last;
    expect(find.byKey(const ValueKey('settings-last-updated')), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-song-count')), findsOneWidget);
    final permissionRight = tester
        .getRect(rowValue('settings-permission'))
        .right;
    final valueRows = [
      'settings-permission',
      'settings-last-updated',
      'settings-song-count',
      'settings-clear-history',
    ];
    for (final rowKey in valueRows) {
      expect(
        tester.getRect(rowValue(rowKey)).right,
        closeTo(permissionRight, 1),
        reason: rowKey,
      );
    }
    final dateValue = tester.widget<Text>(rowValue('settings-last-updated'));
    expect(dateValue.textAlign, TextAlign.right);
    expect(dateValue.maxLines, 2);
    expect(dateValue.overflow, TextOverflow.ellipsis);
    final historyValue = tester.widget<Text>(
      rowValue('settings-clear-history'),
    );
    expect(historyValue.textAlign, TextAlign.right);
    final rescanIcon = find.descendant(
      of: find.byKey(const ValueKey('settings-rescan')),
      matching: find.byType(Icon),
    );
    expect(rescanIcon, findsOneWidget);
    expect(tester.getRect(rescanIcon).right, closeTo(permissionRight, 1));

    // Separación y márgenes del ListView.
    final library = tester.getRect(
      find.byKey(const ValueKey('settings-section-library')),
    );
    final libraryTitle = tester.getRect(
      find.byKey(const ValueKey('settings-title-library')),
    );
    final history = tester.getRect(
      find.byKey(const ValueKey('settings-section-history')),
    );
    final historyTitle = tester.getRect(
      find.byKey(const ValueKey('settings-title-history')),
    );
    final app = tester.getRect(
      find.byKey(const ValueKey('settings-section-app')),
    );
    final appTitle = tester.getRect(
      find.byKey(const ValueKey('settings-title-about')),
    );
    expect(library.left, 20);
    expect(library.right, 360 - 20);
    expect(library.top - libraryTitle.bottom, closeTo(8, 0.5));
    expect(history.top - historyTitle.bottom, closeTo(8, 0.5));
    expect(app.top - appTitle.bottom, closeTo(8, 0.5));
    expect(historyTitle.top - library.bottom, inInclusiveRange(14, 16));
    expect(appTitle.top - history.bottom, inInclusiveRange(14, 16));
    final titleRect = tester.getRect(find.text('Ajustes'));
    expect(libraryTitle.top - titleRect.bottom, inInclusiveRange(18, 20));
    expect(tester.takeException(), isNull);
  });

  testWidgets('ajustes: permiso bloqueado en ajustes abre la configuración', (
    tester,
  ) async {
    final harness = await pumpBloom(
      tester,
      permission: AudioPermissionStatus.permanentlyDenied,
    );
    await tester.tap(find.byKey(const ValueKey('nav-settings')));
    await tester.pumpAndSettle();
    expect(find.text('Bloqueado en ajustes'), findsOneWidget);
    expect(harness.device.scans, 0);

    await tester.tap(find.byKey(const ValueKey('settings-permission')));
    await tester.pumpAndSettle();
    expect(harness.device.settingsOpened, 1);
    expect(harness.device.scans, 0);
    expect(find.text('Bloqueado en ajustes'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ajustes: estado explorando deshabilita Explorar nuevamente', (
    tester,
  ) async {
    final harness = await pumpBloom(
      tester,
      songs: sampleScannedSongs(count: 2),
    );
    await tester.tap(find.byKey(const ValueKey('nav-settings')));
    await tester.pumpAndSettle();
    expect(harness.device.scans, 1);

    final gate = Completer<List<ScannedSong>>();
    harness.device.scanGate = gate;
    await tester.tap(find.byKey(const ValueKey('settings-rescan')));
    await tester.pump();
    expect(find.text('Explorando…'), findsOneWidget);
    expect(harness.device.scans, 2);
    final icon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const ValueKey('settings-rescan')),
        matching: find.byType(Icon),
      ),
    );
    expect(icon.color, BloomColors.disabled);

    // Mientras explora, la fila está deshabilitada.
    await tester.tap(find.byKey(const ValueKey('settings-rescan')));
    await tester.pump();
    expect(harness.device.scans, 2);

    gate.complete(sampleScannedSongs(count: 2));
    await tester.pumpAndSettle();
    expect(find.text('Explorando…'), findsNothing);
    expect(find.text('2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'ajustes: historial múltiple, cancelar y limpiar conserva canciones y playlists',
    (tester) async {
      final harness = await pumpBloom(
        tester,
        songs: sampleScannedSongs(count: 3),
      );
      final repo = DriftPlaylistRepository(harness.db);
      final playlistId = await repo.createPlaylist('Favoritas');
      final songs = await harness.db.songsDao.getAvailableSongs();
      await repo.addSongs(playlistId, [songs.first.id]);
      final searchRepo = DriftSearchRepository(
        harness.db,
        DriftPlaylistRepository(harness.db),
      );
      await searchRepo.saveSearch('jazz');
      await searchRepo.saveSearch('rock');
      await searchRepo.saveSearch('blues');
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('nav-settings')));
      await tester.pumpAndSettle();
      expect(find.text('3 búsquedas'), findsOneWidget);

      Finder rowValue(String rowKey) => find
          .descendant(
            of: find.byKey(ValueKey(rowKey)),
            matching: find.byType(Text),
          )
          .last;
      final permissionRight = tester
          .getRect(rowValue('settings-permission'))
          .right;
      expect(
        tester.getRect(rowValue('settings-clear-history')).right,
        closeTo(permissionRight, 1),
        reason: '3 búsquedas alineado con Concedido',
      );

      // Cancelar conserva el historial.
      await tester.tap(find.byKey(const ValueKey('settings-clear-history')));
      await tester.pumpAndSettle();
      expect(find.text('¿Limpiar historial de búsquedas?'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.text('3 búsquedas'), findsOneWidget);
      expect(await harness.db.searchDao.getRecent(), hasLength(3));

      // Confirmar solo borra el historial de búsquedas.
      await tester.tap(find.byKey(const ValueKey('settings-clear-history')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('settings-clear-history-confirm')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sin búsquedas'), findsOneWidget);
      expect(
        tester.getRect(rowValue('settings-clear-history')).right,
        closeTo(permissionRight, 1),
        reason: 'Sin búsquedas conserva la columna derecha',
      );
      expect(await harness.db.searchDao.getRecent(), isEmpty);
      expect(await harness.db.songsDao.countAvailable(), 3);
      expect(await harness.db.playlistsDao.countPlaylists(), 1);
      expect((await repo.getPlaylists()).single.name, 'Favoritas');
      expect(
        await harness.db.playlistsDao.getPlaylistTracks(playlistId),
        hasLength(1),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ajustes se adapta a 320x720, 360x800 y 393x852 con fuentes ampliadas',
    (tester) async {
      final harness = await pumpBloom(
        tester,
        songs: sampleScannedSongs(count: 4),
      );
      final searchRepo = DriftSearchRepository(
        harness.db,
        DriftPlaylistRepository(harness.db),
      );
      await searchRepo.saveSearch('una búsqueda con texto largo');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nav-settings')));
      await tester.pumpAndSettle();

      for (final (width, height) in [
        (320.0, 720.0),
        (360.0, 800.0),
        (393.0, 852.0),
      ]) {
        tester.view.physicalSize = Size(width * 2, height * 2);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '${width}x$height');
        final libraryCard = find.byKey(
          const ValueKey('settings-section-library'),
        );
        expect(libraryCard, findsOneWidget);
        final cardRect = tester.getRect(libraryCard);
        final header = find.byKey(const ValueKey('settings-title-library'));
        expect(
          tester.getRect(header).left,
          closeTo(cardRect.left + 16, 0.5),
          reason: 'encabezado ${width}x$height',
        );
        final permissionLabel = find.descendant(
          of: libraryCard,
          matching: find.text('Permiso de audio'),
        );
        expect(
          tester.getRect(permissionLabel).left,
          closeTo(cardRect.left + 16, 0.5),
          reason: 'etiqueta ${width}x$height',
        );
        final permissionValue = find
            .descendant(
              of: find.byKey(const ValueKey('settings-permission')),
              matching: find.byType(Text),
            )
            .last;
        final songCountValue = find
            .descendant(
              of: find.byKey(const ValueKey('settings-song-count')),
              matching: find.byType(Text),
            )
            .last;
        expect(
          tester.getRect(songCountValue).right,
          closeTo(tester.getRect(permissionValue).right, 1),
          reason: 'valores ${width}x$height',
        );
        final rescanIcon = find.descendant(
          of: find.byKey(const ValueKey('settings-rescan')),
          matching: find.byType(Icon),
        );
        expect(rescanIcon, findsOneWidget);
        expect(
          tester.getRect(rescanIcon).right,
          closeTo(tester.getRect(permissionValue).right, 1),
          reason: 'icono ${width}x$height',
        );
        final scrollable = find
            .descendant(
              of: find.byType(Scaffold),
              matching: find.byType(Scrollable),
            )
            .last;
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('settings-section-app')),
          120,
          scrollable: scrollable,
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'scroll ${width}x$height',
        );
        expect(
          find.byKey(const ValueKey('settings-section-app')),
          findsOneWidget,
        );
      }

      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.physicalSize = const Size(640, 1440); // 320 x 720
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final scaledScrollable = find
          .descendant(
            of: find.byType(Scaffold),
            matching: find.byType(Scrollable),
          )
          .last;
      tester.state<ScrollableState>(scaledScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      final scaledCard = find.byKey(const ValueKey('settings-section-library'));
      final scaledCardRect = tester.getRect(scaledCard);
      expect(
        tester
            .getRect(find.byKey(const ValueKey('settings-title-library')))
            .left,
        closeTo(scaledCardRect.left + 16, 0.5),
      );
      expect(
        tester
            .getRect(
              find.descendant(
                of: scaledCard,
                matching: find.text('Permiso de audio'),
              ),
            )
            .left,
        closeTo(scaledCardRect.left + 16, 0.5),
      );
      expect(
        tester
            .getRect(
              find
                  .descendant(
                    of: find.byKey(const ValueKey('settings-song-count')),
                    matching: find.byType(Text),
                  )
                  .last,
            )
            .right,
        closeTo(
          tester
              .getRect(
                find
                    .descendant(
                      of: find.byKey(const ValueKey('settings-permission')),
                      matching: find.byType(Text),
                    )
                    .last,
              )
              .right,
          1,
        ),
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('settings-rescan')),
          matching: find.byType(Icon),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(ListView).last, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('settings-section-app')),
        findsOneWidget,
      );
    },
  );
}
