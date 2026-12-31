import 'package:bloom/features/home/presentation/home_page.dart';
import 'package:bloom/features/music_library/presentation/music_page.dart';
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
}
