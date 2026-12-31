import 'package:bloom/app/app_theme.dart';
import 'package:bloom/features/home/presentation/home_page.dart';
import 'package:bloom/features/music_library/presentation/music_page.dart';
import 'package:bloom/shared/widgets/bloom_floating_surface.dart';
import 'package:bloom/shared/widgets/song_tile.dart';
import 'package:bloom/features/player/domain/playback_state.dart';
import 'package:bloom/features/player/presentation/player_transition.dart';
import 'package:bloom/platform/android/audio_library/device_audio_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_harness.dart';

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
}
