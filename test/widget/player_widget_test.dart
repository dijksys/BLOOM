import 'dart:math' as math;

import 'package:bloom/app/app_router.dart';
import 'package:bloom/app/app_theme.dart';
import 'package:bloom/features/player/domain/playback_state.dart';
import 'package:bloom/features/player/presentation/full_player_page.dart';
import 'package:bloom/features/player/presentation/player_providers.dart';
import 'package:bloom/features/player/presentation/player_transition.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/test_harness.dart';

void main() {
  testWidgets('reproducir desde Música actualiza el reproductor compacto', (
    tester,
  ) async {
    final harness = await pumpBloom(
      tester,
      songs: sampleScannedSongs(count: 5),
    );
    final songs = await harness.db.songsDao.getAvailableSongs();
    final firstId = songs.first.id;

    await tester.tap(find.byKey(const ValueKey('nav-music')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('music-song-$firstId')));
    await tester.pumpAndSettle();

    expect(harness.playback.lastOrigin, PlaybackOrigin.music);
    expect(harness.playback.lastStartIndex, 0);
    expect(harness.playback.lastQueue!.map((t) => t.title).toList(), [
      'Pista 01',
      'Pista 02',
      'Pista 03',
      'Pista 04',
      'Pista 05',
    ]);
    expect(harness.playback.state.playing, isTrue);
    expect(find.byKey(const ValueKey('mini-player')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('mini-player')),
        matching: find.text('Pista 01'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('mini-player')),
        matching: find.text('Artista 1'),
      ),
      findsOneWidget,
    );

    // Pausa desde el reproductor compacto.
    await tester.tap(find.byKey(const ValueKey('mini-play-pause')));
    await tester.pumpAndSettle();
    expect(harness.playback.calls, contains('togglePlayPause'));
    expect(harness.playback.state.playing, isFalse);

    // Siguiente desde el reproductor compacto.
    await tester.tap(find.byKey(const ValueKey('mini-next')));
    await tester.pumpAndSettle();
    expect(harness.playback.calls, contains('next'));
    expect(harness.playback.state.currentTrack!.title, 'Pista 02');
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('mini-player')),
        matching: find.text('Pista 02'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'cambios externos del motor (notificación) actualizan la interfaz',
    (tester) async {
      final harness = await pumpBloom(
        tester,
        songs: sampleScannedSongs(count: 3),
      );
      await harness.playback.playQueue([
        const PlaybackTrack(
          songId: 1,
          contentUri: 'content://media/1',
          title: 'Primera',
          artist: 'A',
          durationMs: 60000,
        ),
        const PlaybackTrack(
          songId: 2,
          contentUri: 'content://media/2',
          title: 'Segunda',
          artist: 'B',
          durationMs: 60000,
        ),
      ], origin: PlaybackOrigin.music);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('mini-player')),
          matching: find.text('Primera'),
        ),
        findsOneWidget,
      );

      // El sistema (notificación/pantalla de bloqueo) cambia de pista.
      harness.playback.emit(
        harness.playback.state.copyWith(
          currentTrack: harness.playback.state.queue[1],
          currentIndex: 1,
          duration: const Duration(seconds: 60),
          position: const Duration(seconds: 12),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const ValueKey('mini-player')),
          matching: find.text('Segunda'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'reproductor a pantalla completa: información, controles y progreso',
    (tester) async {
      final harness = await pumpBloom(
        tester,
        songs: sampleScannedSongs(count: 3),
      );
      final songs = await harness.db.songsDao.getAvailableSongs();
      final firstId = songs.first.id;

      await tester.tap(find.byKey(const ValueKey('nav-music')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('music-song-$firstId')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('mini-player')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('player-title')), findsOneWidget);
      expect(find.text('Pista 01'), findsOneWidget);
      expect(find.text('Artista 1'), findsOneWidget);
      expect(find.byKey(const ValueKey('player-technical')), findsOneWidget);
      // El formato se identifica por MIME/extensión; no se inventan bitrate ni
      // frecuencia porque la canción no tiene metadatos técnicos analizados.
      final technical = tester
          .widget<Text>(find.byKey(const ValueKey('player-technical')))
          .data!;
      expect(technical, 'MP3');
      expect(technical.contains('kbps'), isFalse);
      expect(technical.contains('kHz'), isFalse);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('player-elapsed'))).data,
        '0:00',
      );
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('player-duration'))).data,
        '3:00',
      );

      // La tarjeta es independiente y la navegación global sigue visible.
      expect(find.byKey(const ValueKey('player-card')), findsOneWidget);
      for (final key in [
        'nav-home',
        'nav-music',
        'nav-playlists',
        'nav-search',
        'nav-settings',
      ]) {
        expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
      }
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('player-card')),
          matching: find.byKey(const ValueKey('nav-home')),
        ),
        findsNothing,
      );

      // Pausar / reanudar.
      await tester.tap(find.byKey(const ValueKey('player-play-pause')));
      await tester.pumpAndSettle();
      expect(harness.playback.state.playing, isFalse);
      await tester.tap(find.byKey(const ValueKey('player-play-pause')));
      await tester.pumpAndSettle();
      expect(harness.playback.state.playing, isTrue);

      // Siguiente y anterior.
      await tester.tap(find.byKey(const ValueKey('player-next')));
      await tester.pumpAndSettle();
      expect(harness.playback.state.currentTrack!.title, 'Pista 02');
      await tester.tap(find.byKey(const ValueKey('player-previous')));
      await tester.pumpAndSettle();
      expect(harness.playback.state.currentTrack!.title, 'Pista 01');

      // Repetición: desactivada -> toda la cola -> una canción -> desactivada.
      await tester.tap(find.byKey(const ValueKey('player-repeat')));
      await tester.pump();
      expect(harness.playback.state.repeatMode, PlaybackRepeatMode.all);
      await tester.tap(find.byKey(const ValueKey('player-repeat')));
      await tester.pump();
      expect(harness.playback.state.repeatMode, PlaybackRepeatMode.one);
      await tester.tap(find.byKey(const ValueKey('player-repeat')));
      await tester.pump();
      expect(harness.playback.state.repeatMode, PlaybackRepeatMode.off);

      // Aleatorio independiente de la repetición.
      await tester.tap(find.byKey(const ValueKey('player-shuffle')));
      await tester.pump();
      expect(harness.playback.state.shuffleEnabled, isTrue);
      await tester.tap(find.byKey(const ValueKey('player-shuffle')));
      await tester.pump();
      expect(harness.playback.state.shuffleEnabled, isFalse);

      // Progreso interactivo: arrastrar/confirmar busca en el motor.
      final slider = tester.widget<Slider>(
        find.byKey(const ValueKey('player-slider')),
      );
      slider.onChangeEnd!(60000);
      await tester.pumpAndSettle();
      expect(harness.playback.lastSeek, const Duration(minutes: 1));
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('player-elapsed'))).data,
        '1:00',
      );

      // Volver cierra el reproductor completo.
      await tester.tap(find.byKey(const ValueKey('player-back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('nav-home')), findsOneWidget);
    },
  );

  testWidgets(
    'reproductor completo: composición vertical compacta y técnica centrada',
    (tester) async {
      final harness = await pumpBloom(
        tester,
        songs: sampleScannedSongs(count: 3),
      );
      final songs = await harness.db.songsDao.getAvailableSongs();

      await tester.tap(find.byKey(const ValueKey('nav-music')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('music-song-${songs.first.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('mini-player')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Información técnica centrada horizontalmente.
      final technicalFinder = find.byKey(const ValueKey('player-technical'));
      final technicalText = tester.widget<Text>(technicalFinder);
      expect(technicalText.textAlign, TextAlign.center);
      expect(
        find.ancestor(of: technicalFinder, matching: find.byType(Center)),
        findsWidgets,
      );
      final technicalRect = tester.getRect(technicalFinder);
      expect(technicalRect.center.dx, closeTo(180, 0.5));

      // Indicadores temporales separados: izquierda y derecha.
      final elapsedRect = tester.getRect(
        find.byKey(const ValueKey('player-elapsed')),
      );
      final durationRect = tester.getRect(
        find.byKey(const ValueKey('player-duration')),
      );
      expect(elapsedRect.center.dx, lessThan(technicalRect.center.dx));
      expect(durationRect.center.dx, greaterThan(technicalRect.center.dx));
      expect(elapsedRect.left, lessThan(40));
      expect(durationRect.right, greaterThan(320));

      // La técnica queda inmediatamente debajo de la fila de tiempos y por
      // encima de los controles, sin separarse del bloque de progreso.
      final timesBottom = math.max(elapsedRect.bottom, durationRect.bottom);
      final technicalGap = technicalRect.top - timesBottom;
      expect(technicalGap, greaterThanOrEqualTo(8));
      expect(technicalGap, lessThanOrEqualTo(12));
      final controlsFinder = find.byKey(const ValueKey('player-controls'));
      expect(controlsFinder, findsOneWidget);
      final controlsRect = tester.getRect(controlsFinder);
      expect(controlsRect.top, greaterThan(technicalRect.bottom));
      expect(controlsRect.bottom, lessThan(760));

      // Orden de controles: repetir, anterior, play/pausa, siguiente, aleatorio.
      final controlXs = [
        'player-repeat',
        'player-previous',
        'player-play-pause',
        'player-next',
        'player-shuffle',
      ].map((key) => tester.getCenter(find.byKey(ValueKey(key))).dx).toList();
      for (var i = 1; i < controlXs.length; i++) {
        expect(controlXs[i], greaterThan(controlXs[i - 1]));
      }

      // Los controles siguen respondiendo igual que antes.
      await tester.tap(find.byKey(const ValueKey('player-repeat')));
      await tester.pump();
      expect(harness.playback.state.repeatMode, PlaybackRepeatMode.all);
      await tester.tap(find.byKey(const ValueKey('player-shuffle')));
      await tester.pump();
      expect(harness.playback.state.shuffleEnabled, isTrue);
      await tester.tap(find.byKey(const ValueKey('player-play-pause')));
      await tester.pump();
      expect(harness.playback.state.playing, isFalse);
    },
  );

  testWidgets(
    'información técnica bajo los tiempos en 320x720, 360x800 y 393x852',
    (tester) async {
      final harness = await pumpBloom(
        tester,
        songs: sampleScannedSongs(count: 2),
      );
      final songs = await harness.db.songsDao.getAvailableSongs();
      await tester.tap(find.byKey(const ValueKey('nav-music')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('music-song-${songs.first.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('mini-player')));
      await tester.pumpAndSettle();

      for (final (width, height) in [
        (320.0, 720.0),
        (360.0, 800.0),
        (393.0, 852.0),
      ]) {
        tester.view.physicalSize = Size(width * 2, height * 2);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '${width}x$height');

        final cardRect = tester.getRect(
          find.byKey(const ValueKey('player-card')),
        );
        final elapsedRect = tester.getRect(
          find.byKey(const ValueKey('player-elapsed')),
        );
        final durationRect = tester.getRect(
          find.byKey(const ValueKey('player-duration')),
        );
        final technicalRect = tester.getRect(
          find.byKey(const ValueKey('player-technical')),
        );
        final controlsRect = tester.getRect(
          find.byKey(const ValueKey('player-controls')),
        );
        final timesBottom = math.max(elapsedRect.bottom, durationRect.bottom);
        expect(
          technicalRect.top - timesBottom,
          inInclusiveRange(8, 12),
          reason: 'separación técnica ${width}x$height',
        );
        expect(
          technicalRect.center.dx,
          closeTo(cardRect.center.dx, 0.5),
          reason: 'centro ${width}x$height',
        );
        expect(
          technicalRect.bottom,
          lessThan(controlsRect.top),
          reason: 'técnica sobre controles ${width}x$height',
        );
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('player-technical')))
              .textAlign,
          TextAlign.center,
        );
        expect(controlsRect.bottom, lessThanOrEqualTo(cardRect.bottom));
        expect(tester.takeException(), isNull, reason: '${width}x$height');
      }
    },
  );

  testWidgets(
    'reproductor completo se adapta a pantallas bajas con desplazamiento',
    (tester) async {
      final harness = await pumpBloom(
        tester,
        songs: sampleScannedSongs(count: 2),
      );
      final songs = await harness.db.songsDao.getAvailableSongs();
      await tester.tap(find.byKey(const ValueKey('nav-music')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('music-song-${songs.first.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('mini-player')));
      await tester.pumpAndSettle();

      // Reduce la altura disponible manteniendo el ancho de 360 dp.
      tester.view.physicalSize = const Size(720, 1000);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('player-controls')),
        120,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('player-controls')), findsOneWidget);
      // La tarjeta se desplaza internamente; la navegación sigue visible.
      expect(find.byKey(const ValueKey('player-card')), findsOneWidget);
      for (final key in [
        'nav-home',
        'nav-music',
        'nav-playlists',
        'nav-search',
        'nav-settings',
      ]) {
        expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
      }

      await tester.tap(find.byKey(const ValueKey('player-next')));
      await tester.pumpAndSettle();
      expect(harness.playback.state.currentTrack!.title, 'Pista 02');
    },
  );

  testWidgets(
    'reproductor completo: tarjeta y navegación separadas; navegar a Música cierra el reproductor',
    (tester) async {
      final harness = await pumpBloom(
        tester,
        songs: sampleScannedSongs(count: 3),
      );
      final songs = await harness.db.songsDao.getAvailableSongs();
      await tester.tap(find.byKey(const ValueKey('nav-music')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('music-song-${songs.first.id}')));
      await tester.pumpAndSettle();
      final trackBefore = harness.playback.state.currentTrack;
      final queueLength = harness.playback.state.queue.length;
      final callsBefore = List<String>.of(harness.playback.calls);

      await tester.tap(find.byKey(const ValueKey('mini-player')));
      await tester.pumpAndSettle();

      final card = find.byKey(const ValueKey('player-card'));
      expect(card, findsOneWidget);
      for (final key in [
        'player-artwork',
        'player-title',
        'player-artist',
        'player-slider',
        'player-elapsed',
        'player-duration',
        'player-technical',
        'player-controls',
        'nav-home',
        'nav-music',
        'nav-playlists',
        'nav-search',
        'nav-settings',
      ]) {
        expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
      }
      // La navegación no está dentro de la tarjeta del reproductor.
      for (final key in [
        'nav-home',
        'nav-music',
        'nav-playlists',
        'nav-search',
        'nav-settings',
      ]) {
        expect(
          find.descendant(of: card, matching: find.byKey(ValueKey(key))),
          findsNothing,
          reason: key,
        );
      }

      // Tarjeta con superficie propia (Hero) y esquinas redondeadas.
      final cardClip = tester.widget<ClipRRect>(card);
      expect(cardClip.borderRadius, BorderRadius.circular(26));
      final cardSurface = tester.widget<BloomPlayerHeroSurface>(
        find.descendant(
          of: card,
          matching: find.byKey(const ValueKey('player-card-surface')),
        ),
      );
      expect(cardSurface.color, BloomColors.subtle);
      expect(cardSurface.borderRadius, 26);
      expect(cardSurface.borderColor, BloomColors.border);

      // Separación entre tarjeta y navegación: 16–24 dp.
      final cardRect = tester.getRect(card);
      final navTop = tester.getRect(find.byKey(const ValueKey('nav-home'))).top;
      expect(navTop - cardRect.bottom, inInclusiveRange(16, 24));

      // Elegir Música desde la navegación del reproductor completo:
      // actualiza la pestaña, cierra la ruta y mantiene la reproducción.
      await tester.tap(find.byKey(const ValueKey('nav-music')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('player-card')), findsNothing);
      expect(find.byKey(const ValueKey('music-refresh')), findsOneWidget);
      expect(find.byKey(const ValueKey('nav-home')), findsOneWidget);
      expect(harness.playback.state.currentTrack, same(trackBefore));
      expect(harness.playback.state.queue.length, queueLength);
      expect(harness.playback.calls, callsBefore);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('mini-player')),
          matching: find.text(trackBefore!.title),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('reproductor completo cabe en 320x720 sin desbordes', (
    tester,
  ) async {
    final harness = await pumpBloom(
      tester,
      songs: sampleScannedSongs(count: 2),
    );
    final songs = await harness.db.songsDao.getAvailableSongs();
    await tester.tap(find.byKey(const ValueKey('nav-music')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('music-song-${songs.first.id}')));
    await tester.pumpAndSettle();

    // 320 x 720 dp lógicos.
    tester.view.physicalSize = const Size(640, 1440);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('mini-player')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final card = find.byKey(const ValueKey('player-card'));
    expect(card, findsOneWidget);
    for (final key in [
      'nav-home',
      'nav-music',
      'nav-playlists',
      'nav-search',
      'nav-settings',
    ]) {
      expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
    }
    final cardRect = tester.getRect(card);
    final controlsRect = tester.getRect(
      find.byKey(const ValueKey('player-controls')),
    );
    expect(controlsRect.bottom, lessThanOrEqualTo(cardRect.bottom));
    final navTop = tester.getRect(find.byKey(const ValueKey('nav-home'))).top;
    expect(navTop - cardRect.bottom, inInclusiveRange(16, 24));
    // La portada se adapta al ancho útil (70–90 % del interior de la tarjeta).
    final artworkWidth = tester
        .getSize(find.byKey(const ValueKey('player-artwork')))
        .width;
    // En tarjetas < 300 dp el padding interior baja a 12 dp por lado.
    final horizontalPadding = cardRect.width < 300 ? 12.0 : 18.0;
    final innerWidth = cardRect.width - horizontalPadding * 2;
    expect(
      artworkWidth,
      inInclusiveRange(innerWidth * 0.70, innerWidth * 0.90),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('muestra solo metadatos técnicos reales disponibles', (
    tester,
  ) async {
    final harness = await pumpBloom(
      tester,
      songs: sampleScannedSongs(count: 2),
    );
    await harness.playback.playQueue(const [
      PlaybackTrack(
        songId: 99,
        contentUri: 'content://media/99',
        title: 'Sin pérdida',
        artist: 'Artista FLAC',
        fileName: 'tema.flac',
        codec: 'audio/flac',
        mimeType: 'audio/flac',
        sampleRateHz: 44100,
        bitDepth: 16,
        durationMs: 200000,
      ),
    ], origin: PlaybackOrigin.music);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('mini-player')));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const ValueKey('player-technical'))).data,
      'FLAC · 44.1 kHz · 16-bit',
    );
  });

  testWidgets('reproductor completo sin pista muestra estado vacío', (
    tester,
  ) async {
    await pumpBloom(tester, songs: sampleScannedSongs(count: 1));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pushNamed('/player');
    await tester.pumpAndSettle();

    expect(find.text('Nada en reproducción'), findsOneWidget);
    expect(find.byKey(const ValueKey('player-title')), findsNothing);
    expect(find.byKey(const ValueKey('player-card')), findsOneWidget);
    for (final key in [
      'nav-home',
      'nav-music',
      'nav-playlists',
      'nav-search',
      'nav-settings',
    ]) {
      expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
    }
  });

  testWidgets('la expansión del mini reproductor utiliza una transición Hero', (
    tester,
  ) async {
    final harness = await pumpBloom(
      tester,
      songs: sampleScannedSongs(count: 2),
    );
    await harness.playback.playQueue(const [
      PlaybackTrack(
        songId: 1,
        contentUri: 'content://media/1',
        title: 'Pista Hero',
        artist: 'Artista Hero',
        durationMs: 60000,
      ),
    ], origin: PlaybackOrigin.music);
    await tester.pumpAndSettle();

    final mini = find.byKey(const ValueKey('mini-player'));
    expect(mini, findsOneWidget);
    final sourceHero = find.descendant(
      of: mini,
      matching: find.byWidgetPredicate(
        (widget) => widget is Hero && widget.tag == BloomPlayerHeroTags.surface,
      ),
    );
    expect(sourceHero, findsOneWidget);
    // Un único Hero con la etiqueta compartida en la ruta de origen.
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Hero && widget.tag == BloomPlayerHeroTags.surface,
      ),
      findsOneWidget,
    );
    final pillRect = tester.getRect(mini);
    expect(pillRect.height, 64);

    await tester.tap(mini);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.takeException(), isNull);

    // Superficie en vuelo a los 120 ms: crece y no es aún la tarjeta.
    final flightFinder = find.byKey(BloomPlayerHeroTags.flightSurface);
    expect(flightFinder, findsOneWidget);
    final flight120 = tester.widget<BloomPlayerHeroSurface>(flightFinder);
    final rect120 = tester.getRect(flightFinder);
    expect(flight120.borderRadius, inExclusiveRange(26, 32));
    expect(flight120.color, isNot(BloomColors.surface));
    expect(flight120.color, isNot(BloomColors.subtle));
    expect(flight120.boxShadow, isNotEmpty);
    expect(flight120.boxShadow.first.blurRadius, inExclusiveRange(0, 18));
    expect(rect120.height, greaterThan(pillRect.height));
    expect(rect120.width, closeTo(pillRect.width, 1));
    expect(flight120.borderColor, BloomColors.border);

    // El contenido compacto pierde opacidad progresivamente.
    final miniOpacityFinder = find
        .descendant(
          of: find.byKey(BloomPlayerHeroTags.miniContent),
          matching: find.byType(Opacity),
        )
        .first;
    final miniOpacity120 = tester.widget<Opacity>(miniOpacityFinder).opacity;
    expect(miniOpacity120, inExclusiveRange(0, 1));

    // El contenido de PlayerCard aparece progresivamente (fade + escala leve).
    final cardContent = find.byKey(BloomPlayerHeroTags.cardContent);
    final fadeFinder = find.descendant(
      of: cardContent,
      matching: find.byType(FadeTransition),
    );
    expect(fadeFinder, findsOneWidget);
    final fade120 = tester.widget<FadeTransition>(fadeFinder).opacity.value;
    expect(fade120, inExclusiveRange(0, 1));
    final scaleFinder = find.descendant(
      of: cardContent,
      matching: find.byType(ScaleTransition),
    );
    final scale120 = tester.widget<ScaleTransition>(scaleFinder).scale.value;
    expect(scale120, inExclusiveRange(0.97, 1.0));

    // A los 240 ms la superficie sigue creciendo y el contenido compacto ya
    // terminó de ocultarse.
    await tester.pump(const Duration(milliseconds: 120));
    final flight240 = tester.widget<BloomPlayerHeroSurface>(flightFinder);
    final rect240 = tester.getRect(flightFinder);
    expect(rect240.height, greaterThan(rect120.height));
    expect(flight240.borderRadius, lessThan(flight120.borderRadius));
    expect(
      flight240.boxShadow.first.blurRadius,
      lessThan(flight120.boxShadow.first.blurRadius),
    );
    final miniOpacity240 = tester.widget<Opacity>(miniOpacityFinder).opacity;
    expect(miniOpacity240, 0);
    final fade240 = tester.widget<FadeTransition>(fadeFinder).opacity.value;
    expect(fade240, greaterThan(fade120));
    expect(fade240, lessThanOrEqualTo(1));
    expect(tester.takeException(), isNull);

    await tester.pumpAndSettle();
    // La superficie de vuelo termina; queda la tarjeta destino.
    expect(flightFinder, findsNothing);
    expect(find.byKey(const ValueKey('player-card')), findsOneWidget);
    final destinationHero = find.descendant(
      of: find.byKey(const ValueKey('player-card')),
      matching: find.byWidgetPredicate(
        (widget) => widget is Hero && widget.tag == BloomPlayerHeroTags.surface,
      ),
    );
    expect(destinationHero, findsOneWidget);
    final cardSurface = tester.widget<BloomPlayerHeroSurface>(
      find.byKey(const ValueKey('player-card-surface')),
    );
    expect(cardSurface.borderRadius, 26);
    expect(cardSurface.color, BloomColors.subtle);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'el reproductor completo vuelve a la píldora mediante Hero inverso',
    (tester) async {
      final harness = await pumpBloom(
        tester,
        songs: sampleScannedSongs(count: 2),
      );
      await harness.playback.playQueue(const [
        PlaybackTrack(
          songId: 1,
          contentUri: 'content://media/1',
          title: 'Pista Hero',
          artist: 'Artista Hero',
          durationMs: 60000,
        ),
      ], origin: PlaybackOrigin.music);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('mini-player')));
      await tester.pumpAndSettle();
      final cardRect = tester.getRect(
        find.byKey(const ValueKey('player-card')),
      );
      final trackBefore = harness.playback.state.currentTrack;
      final queueBefore = List.of(harness.playback.state.queue);
      final callsBefore = List.of(harness.playback.calls);

      await tester.tap(find.byKey(const ValueKey('player-back')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.takeException(), isNull);
      final flightFinder = find.byKey(BloomPlayerHeroTags.flightSurface);
      expect(flightFinder, findsOneWidget);
      final flight120 = tester.widget<BloomPlayerHeroSurface>(flightFinder);
      final rect120 = tester.getRect(flightFinder);
      expect(flight120.borderRadius, inExclusiveRange(26, 32));
      expect(rect120.height, lessThan(cardRect.height));
      expect(rect120.height, greaterThan(64));

      await tester.pump(const Duration(milliseconds: 120));
      final flight240 = tester.widget<BloomPlayerHeroSurface>(flightFinder);
      final rect240 = tester.getRect(flightFinder);
      expect(rect240.height, lessThan(rect120.height));
      expect(rect240.height, greaterThan(64));
      expect(flight240.borderRadius, greaterThan(flight120.borderRadius));
      expect(flight240.color, isNot(BloomColors.subtle));
      expect(tester.takeException(), isNull);

      await tester.pumpAndSettle();
      expect(find.byKey(BloomPlayerHeroTags.flightSurface), findsNothing);
      expect(find.byKey(const ValueKey('player-card')), findsNothing);
      expect(find.byKey(const ValueKey('mini-player')), findsOneWidget);
      final miniSurface = tester.widget<BloomPlayerHeroSurface>(
        find.byKey(const ValueKey('mini-player-surface')),
      );
      expect(miniSurface.borderRadius, 32);
      expect(miniSurface.color, BloomColors.surface);
      final miniOpacity = tester
          .widget<Opacity>(
            find
                .descendant(
                  of: find.byKey(BloomPlayerHeroTags.miniContent),
                  matching: find.byType(Opacity),
                )
                .first,
          )
          .opacity;
      expect(miniOpacity, 1);
      expect(harness.playback.state.currentTrack, same(trackBefore));
      expect(harness.playback.state.queue, queueBefore);
      expect(harness.playback.calls, callsBefore);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('el botón atrás de Android minimiza el reproductor con Hero', (
    tester,
  ) async {
    final harness = await pumpBloom(
      tester,
      songs: sampleScannedSongs(count: 1),
    );
    await harness.playback.playQueue(const [
      PlaybackTrack(
        songId: 1,
        contentUri: 'content://media/1',
        title: 'Pista Hero',
        artist: 'Artista Hero',
        durationMs: 60000,
      ),
    ], origin: PlaybackOrigin.music);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('mini-player')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('player-card')), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.byKey(BloomPlayerHeroTags.flightSurface), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('player-card')), findsNothing);
    expect(find.byKey(const ValueKey('mini-player')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pulsaciones repetidas en el MiniPlayer no apilan rutas', (
    tester,
  ) async {
    final harness = await pumpBloom(
      tester,
      songs: sampleScannedSongs(count: 1),
    );
    await harness.playback.playQueue(const [
      PlaybackTrack(
        songId: 1,
        contentUri: 'content://media/1',
        title: 'Pista Hero',
        artist: 'Artista Hero',
        durationMs: 60000,
      ),
    ], origin: PlaybackOrigin.music);
    await tester.pumpAndSettle();
    final mini = find.byKey(const ValueKey('mini-player'));
    await tester.tap(mini);
    await tester.tap(mini, warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.byType(FullPlayerPage), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('player-back')));
    await tester.pumpAndSettle();
    // Una sola ruta apilada: un único pop vuelve a AppShell.
    expect(find.byKey(const ValueKey('player-card')), findsNothing);
    expect(find.byKey(const ValueKey('mini-player')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('los controles del MiniPlayer no abren el reproductor completo', (
    tester,
  ) async {
    final harness = await pumpBloom(
      tester,
      songs: sampleScannedSongs(count: 2),
    );
    await harness.playback.playQueue(const [
      PlaybackTrack(
        songId: 1,
        contentUri: 'content://media/1',
        title: 'Pista Hero',
        artist: 'Artista Hero',
        durationMs: 60000,
      ),
    ], origin: PlaybackOrigin.music);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('mini-play-pause')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('player-card')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('mini-next')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('player-card')), findsNothing);
    expect(harness.playback.calls, contains('togglePlayPause'));
    expect(harness.playback.calls, contains('next'));
    expect(find.byKey(const ValueKey('mini-player')), findsOneWidget);
  });

  testWidgets(
    'navegar desde el reproductor completo cierra con animación y conserva la reproducción',
    (tester) async {
      final harness = await pumpBloom(
        tester,
        songs: sampleScannedSongs(count: 3),
      );
      final songs = await harness.db.songsDao.getAvailableSongs();
      await tester.tap(find.byKey(const ValueKey('nav-music')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('music-song-${songs.first.id}')));
      await tester.pumpAndSettle();
      final trackBefore = harness.playback.state.currentTrack;
      final positionBefore = harness.playback.state.position;
      final queueBefore = List.of(harness.playback.state.queue);

      const targets = [
        ('nav-home', 'Inicio'),
        ('nav-music', 'Música'),
        ('nav-playlists', 'Playlists'),
        ('nav-search', 'Buscar'),
        ('nav-settings', 'Ajustes'),
      ];
      for (final (navKey, title) in targets) {
        final callsBefore = List.of(harness.playback.calls);
        await tester.tap(find.byKey(const ValueKey('mini-player')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('player-card')), findsOneWidget);

        await tester.tap(find.byKey(ValueKey(navKey)));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        expect(
          find.byKey(BloomPlayerHeroTags.flightSurface),
          findsOneWidget,
          reason: 'cierre animado hacia $navKey',
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('player-card')), findsNothing);
        expect(find.byKey(const ValueKey('mini-player')), findsOneWidget);
        expect(find.text(title), findsOneWidget, reason: title);
        expect(harness.playback.state.currentTrack, same(trackBefore));
        expect(harness.playback.state.position, positionBefore);
        expect(harness.playback.state.queue, queueBefore);
        expect(harness.playback.calls, callsBefore);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'la transición soporta títulos y artistas extensos en pantalla estrecha',
    (tester) async {
      final harness = await pumpBloom(
        tester,
        songs: sampleScannedSongs(count: 1),
      );
      await harness.playback.playQueue(const [
        PlaybackTrack(
          songId: 7,
          contentUri: 'content://media/7',
          title: 'Un título extraordinariamente largo que necesita dos líneas completas para mostrarse',
          artist: 'Un artista con un nombre igualmente extenso que debe truncarse correctamente',
          durationMs: 180000,
        ),
      ], origin: PlaybackOrigin.music);
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(640, 1440); // 320 x 720
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('mini-player')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.takeException(), isNull);
      expect(find.byKey(BloomPlayerHeroTags.flightSurface), findsOneWidget);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('player-title')), findsOneWidget);
      expect(find.byKey(const ValueKey('player-artist')), findsOneWidget);
      expect(find.byKey(const ValueKey('player-controls')), findsOneWidget);
      for (final key in [
        'nav-home',
        'nav-music',
        'nav-playlists',
        'nav-search',
        'nav-settings',
      ]) {
        expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
      }

      // Cambios de pista, play/pausa y progreso con el reproductor abierto.
      harness.playback.emit(
        harness.playback.state.copyWith(
          currentTrack: const PlaybackTrack(
            songId: 8,
            contentUri: 'content://media/8',
            title: 'Otra pista',
            artist: 'Otro artista',
            durationMs: 90000,
          ),
          currentIndex: 0,
          position: const Duration(seconds: 30),
          duration: const Duration(seconds: 90),
          playing: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Otra pista'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ruta directa del reproductor sin MiniPlayer no lanza errores de Hero',
    (tester) async {
      final fake = FakePlaybackController(
        const PlaybackState(
          currentTrack: PlaybackTrack(
            songId: 1,
            contentUri: 'content://media/1',
            title: 'Directa',
            artist: 'Artista',
            durationMs: 60000,
          ),
          queue: [
            PlaybackTrack(
              songId: 1,
              contentUri: 'content://media/1',
              title: 'Directa',
              artist: 'Artista',
              durationMs: 60000,
            ),
          ],
          duration: Duration(seconds: 60),
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [playbackControllerProvider.overrideWithValue(fake)],
          child: MaterialApp(
            theme: buildBloomTheme(),
            home: const Scaffold(body: SizedBox.shrink()),
            onGenerateRoute: onGenerateAppRoute,
          ),
        ),
      );
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.pushNamed(AppRoutes.player);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.takeException(), isNull);
      // Sin Hero de origen no hay vuelo; se usa la transición discreta.
      expect(find.byKey(BloomPlayerHeroTags.flightSurface), findsNothing);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('player-card')), findsOneWidget);
      expect(find.text('Directa'), findsOneWidget);
      expect(find.byKey(const ValueKey('nav-home')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // El botón volver también funciona en la ruta directa.
      await tester.tap(find.byKey(const ValueKey('player-back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('player-card')), findsNothing);
      expect(find.byKey(const ValueKey('nav-home')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'con animaciones desactivadas el reproductor abre sin vuelo Hero',
    (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final harness = await pumpBloom(
        tester,
        songs: sampleScannedSongs(count: 1),
      );
      await harness.playback.playQueue(const [
        PlaybackTrack(
          songId: 1,
          contentUri: 'content://media/1',
          title: 'Pista Hero',
          artist: 'Artista Hero',
          durationMs: 60000,
        ),
      ], origin: PlaybackOrigin.music);
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Hero && widget.tag == BloomPlayerHeroTags.surface,
        ),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('mini-player')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.byKey(BloomPlayerHeroTags.flightSurface), findsNothing);
      expect(find.byKey(const ValueKey('player-card')), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('player-card')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('player-back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('player-card')), findsNothing);
      expect(find.byKey(const ValueKey('mini-player')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
