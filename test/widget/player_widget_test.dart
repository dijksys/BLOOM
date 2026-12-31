import 'package:bloom/app/app_theme.dart';
import 'package:bloom/features/player/domain/playback_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

      // Controles inmediatamente debajo de la información técnica, sin Spacer.
      final controlsFinder = find.byKey(const ValueKey('player-controls'));
      expect(controlsFinder, findsOneWidget);
      final controlsRect = tester.getRect(controlsFinder);
      final gap = controlsRect.top - technicalRect.bottom;
      expect(gap, greaterThanOrEqualTo(12));
      expect(gap, lessThanOrEqualTo(28));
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

      // Tarjeta con superficie propia y esquinas redondeadas.
      final cardContainer = tester.widget<Container>(card);
      final cardDecoration = cardContainer.decoration! as BoxDecoration;
      expect(cardDecoration.color, BloomColors.subtle);
      expect(cardDecoration.borderRadius, BorderRadius.circular(26));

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
    final innerWidth = cardRect.width - 36; // padding interior 18 * 2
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
}
