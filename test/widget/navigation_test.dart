import 'package:bloom/app/app_theme.dart';
import 'package:bloom/features/home/presentation/home_page.dart';
import 'package:bloom/features/music_library/domain/song.dart';
import 'package:bloom/features/playlists/data/drift_playlist_repository.dart';
import 'package:bloom/features/music_library/presentation/music_page.dart';
import 'package:bloom/shared/widgets/bloom_floating_surface.dart';
import 'package:bloom/shared/widgets/song_tile.dart';
import 'package:bloom/features/player/domain/playback_state.dart';
import 'package:bloom/features/player/presentation/player_transition.dart';
import 'package:bloom/platform/android/audio_library/device_audio_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_harness.dart';

Future<void> _recordValidPlay(
  BloomHarness harness, {
  required int songId,
  int? playlist,
  required int at,
}) async {
  final session = await harness.db.playbackDao.createSession(
    songId: songId,
    playlistId: playlist,
    startedAtMs: at - 1000,
  );
  await harness.db.playbackDao.countValidPlay(
    sessionId: session,
    songId: songId,
    listenedMs: 30000,
    completed: false,
    playedAtMs: at,
  );
}

Finder _topCards() => find.byWidgetPredicate((widget) {
  final key = widget.key;
  if (key is! ValueKey<String>) return false;
  return key.value.startsWith('home-top-song-') ||
      key.value.startsWith('home-top-playlist-');
});

void main() {
  testWidgets('estado vacío sin permiso: explica y solicita acceso', (
    tester,
  ) async {
    final harness = await pumpBloom(
      tester,
      permission: AudioPermissionStatus.denied,
    );

    expect(harness.device.permissionRequests, 1);
    expect(harness.device.scans, 0);
    expect(find.text('Concede acceso a tu música'), findsOneWidget);
    expect(find.text('Conceder permiso'), findsOneWidget);
    expect(find.byKey(const ValueKey('mini-player')), findsNothing);
    expect(find.byKey(const ValueKey('nav-home')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-music')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-playlists')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-search')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-settings')), findsOneWidget);
  });

  testWidgets('permiso bloqueado: ofrece abrir ajustes del sistema', (
    tester,
  ) async {
    final harness = await pumpBloom(
      tester,
      permission: AudioPermissionStatus.permanentlyDenied,
    );

    expect(find.text('Permiso de audio bloqueado'), findsOneWidget);
    await tester.tap(find.text('Abrir ajustes'));
    await tester.pumpAndSettle();
    expect(harness.device.settingsOpened, 1);
  });

  testWidgets('conceder permiso escanea y muestra la biblioteca real', (
    tester,
  ) async {
    final harness = await pumpBloom(
      tester,
      permission: AudioPermissionStatus.denied,
    );

    harness.device.permission = AudioPermissionStatus.granted;
    harness.device.songs = sampleScannedSongs(count: 10);
    await tester.tap(find.text('Conceder permiso'));
    await tester.pumpAndSettle();

    expect(harness.device.scans, 1);
    expect(find.text('10 canciones · 0 playlists'), findsOneWidget);
    expect(find.text('Más escuchadas'), findsOneWidget);
    expect(find.text('Mis canciones'), findsOneWidget);
    expect(find.byKey(const ValueKey('home-see-more')), findsOneWidget);
    // Orden alfabético por título y máximo 8 canciones en Inicio.
    expect(find.text('Pista 01'), findsOneWidget);
    expect(await harness.db.songsDao.countAvailable(), 10);
    final homeScrollable = find.descendant(
      of: find.byType(HomePage),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Pista 08'),
      160,
      scrollable: homeScrollable.first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Pista 08'), findsOneWidget);
    expect(find.text('Pista 09'), findsNothing);
    // Sin reproducciones no se inventan elementos en Más escuchadas.
    expect(find.textContaining('Aún no hay reproducciones'), findsOneWidget);
  });

  testWidgets('navegación con las dos píldoras entre las cinco secciones', (
    tester,
  ) async {
    await pumpBloom(tester, songs: sampleScannedSongs(count: 10));

    expect(find.text('Inicio'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-music')));
    await tester.pumpAndSettle();
    expect(find.byType(MusicPage), findsOneWidget);
    expect(find.text('Música'), findsOneWidget);
    expect(find.text('10 canciones'), findsOneWidget);
    expect(find.text('Pista 10'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-playlists')));
    await tester.pumpAndSettle();
    expect(find.text('Playlists'), findsOneWidget);
    expect(find.text('Sin playlists'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-search')));
    await tester.pumpAndSettle();
    expect(find.text('Buscar'), findsOneWidget);
    expect(find.text('Busca en tu música'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-settings')));
    await tester.pumpAndSettle();
    expect(find.text('Ajustes'), findsOneWidget);
    expect(find.text('Biblioteca musical'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('BLOOM'),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('BLOOM'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-home')));
    await tester.pumpAndSettle();
    expect(find.text('Inicio'), findsOneWidget);
    expect(find.text('Mis canciones'), findsOneWidget);
  });

  testWidgets('Ver más en Inicio abre la sección Música', (tester) async {
    await pumpBloom(tester, songs: sampleScannedSongs(count: 10));

    await tester.ensureVisible(find.byKey(const ValueKey('home-see-more')));
    await tester.tap(find.byKey(const ValueKey('home-see-more')));
    await tester.pumpAndSettle();

    expect(find.byType(MusicPage), findsOneWidget);
    expect(find.text('10 canciones'), findsOneWidget);
  });

  testWidgets('sin reproducción no aparece el reproductor compacto', (
    tester,
  ) async {
    await pumpBloom(tester, songs: sampleScannedSongs(count: 3));
    expect(find.byKey(const ValueKey('mini-player')), findsNothing);
    expect(find.byKey(const ValueKey('mini-play-pause')), findsNothing);
    expect(find.byKey(const ValueKey('nav-home')), findsOneWidget);
  });

  testWidgets(
    'floating pills: overlay transparente, desenfoque individual y mini reproductor blanco',
    (tester) async {
      final harness = await pumpBloom(
        tester,
        songs: sampleScannedSongs(count: 2),
      );
      await harness.playback.playQueue(const [
        PlaybackTrack(
          songId: 1,
          contentUri: 'content://media/1',
          title: 'Pista',
          artist: 'Artista',
          durationMs: 60000,
        ),
      ], origin: PlaybackOrigin.music);
      await tester.pumpAndSettle();

      final navHome = find.byKey(const ValueKey('nav-home'));
      final navSettings = find.byKey(const ValueKey('nav-settings'));

      // El contenido ocupa toda la altura disponible (detrás de las píldoras)
      // y el overlay no tiene fondo exterior propio.
      expect(tester.getSize(find.byType(IndexedStack)).height, 800);
      expect(
        find.ancestor(of: navHome, matching: find.byType(ColoredBox)),
        findsNothing,
      );

      final mainPill = find
          .ancestor(of: navHome, matching: find.byType(BloomFloatingSurface))
          .first;
      final settingsPill = find
          .ancestor(
            of: navSettings,
            matching: find.byType(BloomFloatingSurface),
          )
          .first;
      final miniSurface = find
          .descendant(
            of: find.byKey(const ValueKey('mini-player')),
            matching: find.byType(BloomPlayerHeroSurface),
          )
          .first;

      // Mini reproductor: se conserva blanco opaco con radio 32.
      final miniSurfaceWidget = tester.widget<BloomPlayerHeroSurface>(
        miniSurface,
      );
      expect(miniSurfaceWidget.color, BloomColors.surface);
      expect(miniSurfaceWidget.borderRadius, 32);
      expect(miniSurfaceWidget.boxShadow, isNotEmpty);

      // Píldoras: superficie translúcida (~92 % blanco) con blur propio.
      expect(BloomFloatingSurface.surfaceColor.a, inInclusiveRange(0.88, 0.94));
      for (final pill in [mainPill, settingsPill]) {
        expect(tester.getSize(pill).height, 64);
        final surface = tester.widget<BloomFloatingSurface>(pill);
        expect(surface.borderRadius, 32);
        final blur = find.descendant(
          of: pill,
          matching: find.byType(BackdropFilter),
        );
        expect(blur, findsOneWidget);
        expect(
          find.ancestor(of: blur, matching: find.byType(ClipRRect)),
          findsWidgets,
        );
      }
      // Solo hay dos BackdropFilter (las dos píldoras) y ninguno global ni
      // aplicado al contenido.
      expect(find.byType(BackdropFilter), findsNWidgets(2));
      expect(
        find.descendant(
          of: find.byType(IndexedStack),
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );

      final miniRect = tester.getRect(miniSurface);
      final mainRect = tester.getRect(mainPill);
      final settingsRect = tester.getRect(settingsPill);
      expect(miniRect.height, 64);
      expect(settingsRect.width, 64);
      expect(settingsRect.height, 64);
      // 16 dp entre reproductor compacto y píldoras; 14 dp entre píldoras.
      expect(mainRect.top - miniRect.bottom, closeTo(16, 0.5));
      expect(settingsRect.left - mainRect.right, closeTo(14, 0.5));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'el contenido se desplaza por detrás de las píldoras y la última fila queda visible',
    (tester) async {
      final harness = await pumpBloom(
        tester,
        songs: sampleScannedSongs(count: 20),
      );
      await harness.playback.playQueue(const [
        PlaybackTrack(
          songId: 1,
          contentUri: 'content://media/1',
          title: 'Pista',
          artist: 'Artista',
          durationMs: 60000,
        ),
      ], origin: PlaybackOrigin.music);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nav-music')));
      await tester.pumpAndSettle();

      final musicScrollable = find
          .descendant(
            of: find.byType(MusicPage),
            matching: find.byType(Scrollable),
          )
          .first;
      final mainPill = find
          .ancestor(
            of: find.byKey(const ValueKey('nav-home')),
            matching: find.byType(BloomFloatingSurface),
          )
          .first;
      final pillTop = tester.getRect(mainPill).top;

      // A mitad de scroll hay filas dibujadas por debajo del borde superior
      // del overlay: el contenido pasa por detrás de las píldoras.
      await tester.drag(musicScrollable, const Offset(0, -400));
      await tester.pumpAndSettle();
      final tilesBehind = find.byType(SongTile).evaluate().where((element) {
        final box = element.renderObject as RenderBox?;
        if (box == null || !box.hasSize) return false;
        final rect = box.localToGlobal(Offset.zero) & box.size;
        return rect.bottom > pillTop && rect.top < 800;
      });
      expect(tilesBehind, isNotEmpty);

      // Al final del scroll, la última canción queda completamente por encima
      // de las píldoras (no queda oculta permanentemente).
      await tester.scrollUntilVisible(
        find.text('Pista 20'),
        200,
        scrollable: musicScrollable,
        maxScrolls: 80,
      );
      await tester.pumpAndSettle();
      final lastTile = find.ancestor(
        of: find.text('Pista 20'),
        matching: find.byType(SongTile),
      );
      expect(lastTile, findsOneWidget);
      expect(
        tester.getRect(lastTile).bottom,
        lessThanOrEqualTo(tester.getRect(mainPill).top),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Más escuchadas usa tarjetas horizontales compactas en 2x3', (
    tester,
  ) async {
    final base = sampleScannedSongs(count: 8);
    final longTitle =
        'Un título extremadamente largo que debe truncarse en la tarjeta';
    final longArtist =
        'Un artista con un nombre igualmente extenso que debe truncarse';
    final scanned = [
      ScannedSong(
        sourceId: base[0].sourceId,
        contentUri: base[0].contentUri,
        title: longTitle,
        artist: longArtist,
        album: base[0].album,
        fileName: base[0].fileName,
        durationMs: base[0].durationMs,
        mimeType: base[0].mimeType,
        fileSize: base[0].fileSize,
        modifiedAt: base[0].modifiedAt,
      ),
      ...base.sublist(1),
    ];
    final harness = await pumpBloom(tester, songs: scanned);
    final all = await harness.db.songsDao.getAvailableSongs();
    final longSong = all.firstWhere((song) => song.title == longTitle);
    final others = all.where((song) => song.id != longSong.id).take(5).toList();
    final topSix = [longSong, ...others];
    for (var i = 0; i < topSix.length; i++) {
      for (var n = 0; n < 6 - i; n++) {
        await _recordValidPlay(
          harness,
          songId: topSix[i].id,
          at: 100 + i * 20 + n,
        );
      }
    }
    await tester.pumpAndSettle();

    expect(find.text('Más escuchadas'), findsOneWidget);
    final cards = _topCards();
    expect(cards, findsNWidgets(6));
    final rects = [
      for (final song in topSix)
        tester.getRect(find.byKey(ValueKey('home-top-song-${song.id}'))),
    ];
    // Dos columnas, tres filas, alturas uniformes y separación de 12 dp.
    const expectedWidth = (360 - 40 - 12) / 2;
    for (final rect in rects) {
      expect(rect.width, closeTo(expectedWidth, 0.1));
      expect(rect.height, closeTo(78, 0.1));
    }
    final rowTops = rects.map((rect) => rect.top).toSet().toList()..sort();
    expect(rowTops, hasLength(3));
    expect(rects[0].left, closeTo(20, 0.1));
    expect(rects[1].left, closeTo(20 + expectedWidth + 12, 0.1));
    expect(rects[1].left - rects[0].right, closeTo(12, 0.1));
    expect(rowTops[1] - rowTops[0], closeTo(78 + 12, 0.1));
    expect(rowTops[2] - rowTops[1], closeTo(78 + 12, 0.1));
    expect(rects[0].top, closeTo(rects[1].top, 0.1));
    expect(rects[2].top, closeTo(rects[3].top, 0.1));
    expect(rects[4].top, closeTo(rects[5].top, 0.1));

    // Portadas cuadradas pequeñas, a la izquierda del texto.
    final firstCard = find.byKey(ValueKey('home-top-song-${longSong.id}'));
    final artwork = find.byKey(
      ValueKey('home-top-artwork-song-${longSong.id}'),
    );
    expect(artwork, findsOneWidget);
    final artworkRect = tester.getRect(artwork);
    expect(artworkRect.width, inInclusiveRange(44, 56));
    expect(artworkRect.height, closeTo(artworkRect.width, 0.1));
    expect(artworkRect.width, lessThan(rects[0].width / 2));
    expect(artworkRect.left, closeTo(rects[0].left + 9, 0.1));

    final titleFinder = find.descendant(
      of: firstCard,
      matching: find.text(longTitle),
    );
    final subtitleFinder = find.descendant(
      of: firstCard,
      matching: find.text(longArtist),
    );
    expect(titleFinder, findsOneWidget);
    expect(subtitleFinder, findsOneWidget);
    final titleRect = tester.getRect(titleFinder);
    final subtitleRect = tester.getRect(subtitleFinder);
    expect(titleRect.left, greaterThanOrEqualTo(artworkRect.right + 7));
    expect(titleRect.left, closeTo(subtitleRect.left, 0.1));
    expect(subtitleRect.top, greaterThanOrEqualTo(titleRect.bottom));
    expect(titleRect.right, lessThanOrEqualTo(rects[0].right - 8));

    final texts = tester
        .widgetList<Text>(
          find.descendant(of: firstCard, matching: find.byType(Text)),
        )
        .toList();
    expect(texts, hasLength(2));
    expect(texts[0].maxLines, 1);
    expect(texts[0].overflow, TextOverflow.ellipsis);
    expect(texts[0].style!.fontSize, 13);
    expect(texts[0].style!.fontWeight, FontWeight.w600);
    expect(texts[0].textAlign, isNot(TextAlign.right));
    expect(texts[1].maxLines, 1);
    expect(texts[1].overflow, TextOverflow.ellipsis);
    expect(texts[1].style!.fontSize, 12);
    expect(texts[1].style!.color, BloomColors.textSecondary);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Más escuchadas conserva reproducción de canciones y playlists', (
    tester,
  ) async {
    final harness = await pumpBloom(
      tester,
      songs: sampleScannedSongs(count: 8),
    );
    final songs = await harness.db.songsDao.getAvailableSongs();
    final repo = DriftPlaylistRepository(harness.db);
    final playlistId = await repo.createPlaylist('Top playlist');
    await repo.addSongs(playlistId, [songs[3].id]);

    await _recordValidPlay(harness, songId: songs[1].id, at: 100);
    await _recordValidPlay(harness, songId: songs[1].id, at: 200);
    await _recordValidPlay(harness, songId: songs[1].id, at: 300);
    await _recordValidPlay(harness, songId: songs[0].id, at: 400);
    for (var i = 0; i < 3; i++) {
      await _recordValidPlay(
        harness,
        songId: songs[3].id,
        playlist: playlistId,
        at: 500 + i,
      );
    }
    await tester.pumpAndSettle();

    final playlistCard = find.byKey(ValueKey('home-top-playlist-$playlistId'));
    final songCard = find.byKey(ValueKey('home-top-song-${songs[1].id}'));
    expect(playlistCard, findsOneWidget);
    expect(
      find.byKey(ValueKey('home-top-artwork-playlist-$playlistId')),
      findsOneWidget,
    );
    expect(songCard, findsOneWidget);
    expect(
      find.byKey(ValueKey('home-top-artwork-song-${songs[1].id}')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: playlistCard, matching: find.text('Top playlist')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: playlistCard, matching: find.text('1 canción')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: songCard, matching: find.text('Artista 2')),
      findsOneWidget,
    );

    await tester.tap(playlistCard);
    await tester.pumpAndSettle();
    expect(harness.playback.lastOrigin, PlaybackOrigin.home);
    expect(harness.playback.lastPlaylistId, playlistId);
    expect(harness.playback.lastQueue!.single.title, 'Pista 04');

    await tester.ensureVisible(songCard);
    await tester.tap(songCard);
    await tester.pumpAndSettle();
    expect(harness.playback.lastOrigin, PlaybackOrigin.home);
    expect(harness.playback.lastQueue!.map((t) => t.title).toList(), [
      'Pista 04',
      'Pista 02',
      'Pista 01',
    ]);
    expect(harness.playback.lastStartIndex, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Más escuchadas se adapta a resoluciones y texto ampliado sin overflow',
    (tester) async {
      final harness = await pumpBloom(
        tester,
        songs: sampleScannedSongs(count: 6),
      );
      final songs = await harness.db.songsDao.getAvailableSongs();
      for (var i = 0; i < songs.length; i++) {
        for (var n = 0; n < songs.length - i; n++) {
          await _recordValidPlay(
            harness,
            songId: songs[i].id,
            at: 100 + i * 10 + n,
          );
        }
      }
      await tester.pumpAndSettle();

      Future<void> checkGrid(double width, double height) async {
        final scrollable = find
            .descendant(
              of: find.byType(HomePage),
              matching: find.byType(Scrollable),
            )
            .first;
        tester.state<ScrollableState>(scrollable).position.jumpTo(0);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '${width}x$height');
        expect(_topCards(), findsNWidgets(6));
        final rects = [
          for (final song in songs)
            tester.getRect(find.byKey(ValueKey('home-top-song-${song.id}'))),
        ];
        for (final rect in rects) {
          expect(rect.height, inInclusiveRange(72, 80));
        }
        for (final song in songs) {
          final art = tester.getRect(
            find.byKey(ValueKey('home-top-artwork-song-${song.id}')),
          );
          expect(art.width, inInclusiveRange(44, 56));
          expect(art.height, closeTo(art.width, 0.1));
        }
        final tops = rects.map((r) => r.top).toSet()
          ..removeWhere((top) => !rects.any((r) => (r.top - top).abs() < 0.1));
        expect(tops, hasLength(3));
        final lefts = rects.map((r) => r.left).toSet();
        expect(lefts, hasLength(2));
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('home-see-more')),
          120,
          scrollable: scrollable,
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('home-see-more')), findsOneWidget);
        expect(
          tester.takeException(),
          isNull,
          reason: 'scroll ${width}x$height',
        );
      }

      for (final (width, height) in [
        (320.0, 720.0),
        (360.0, 800.0),
        (393.0, 852.0),
      ]) {
        tester.view.physicalSize = Size(width * 2, height * 2);
        await tester.pumpAndSettle();
        await checkGrid(width, height);
      }

      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.physicalSize = const Size(640, 1440); // 320 x 720
      await tester.pumpAndSettle();
      await checkGrid(320, 720);
      expect(tester.takeException(), isNull);
    },
  );
}
