import 'package:bloom/features/playlists/data/drift_playlist_repository.dart';
import 'package:bloom/features/player/domain/playback_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_harness.dart';

Future<void> _openPlaylists(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('nav-playlists')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'flujo completo de playlist: crear, añadir, reproducir, quitar, renombrar y eliminar',
    (tester) async {
      final harness = await pumpBloom(
        tester,
        songs: sampleScannedSongs(count: 3),
      );
      final songs = await harness.db.songsDao.getAvailableSongs();
      await _openPlaylists(tester);

      // Crear playlist desde el estado vacío.
      await tester.tap(find.text('Crear playlist').first);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('playlist-name-field')),
        '  Favoritas  ',
      );
      await tester.tap(find.byKey(const ValueKey('playlist-name-confirm')));
      await tester.pumpAndSettle();

      expect(find.text('Favoritas'), findsOneWidget);
      expect(find.text('0 canciones'), findsOneWidget);
      expect(find.text('Sin playlists'), findsNothing);

      // Abrir la playlist.
      await tester.tap(find.text('Favoritas'));
      await tester.pumpAndSettle();
      expect(
        find.text('Esta playlist aún no tiene canciones.'),
        findsOneWidget,
      );
      final playButton = tester.widget<FilledButton>(
        find.byKey(const ValueKey('playlist-play')),
      );
      expect(
        playButton.onPressed,
        isNull,
      ); // sin canciones no se puede reproducir.

      // Añadir dos canciones (en orden inverso al alfabético).
      await tester.tap(find.byKey(const ValueKey('playlist-add-songs')));
      await tester.pumpAndSettle();
      expect(find.text('Añadir canciones'), findsOneWidget);
      await tester.tap(find.byKey(ValueKey('add-song-${songs[2].id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('add-song-${songs[0].id}')));
      await tester.pumpAndSettle();
      // Tocar de nuevo una canción ya añadida no la duplica.
      await tester.tap(find.byKey(ValueKey('add-song-${songs[0].id}')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('back-button')));
      await tester.pumpAndSettle();
      expect(find.text('2 canciones'), findsOneWidget);

      // Reproducir la playlist conserva el orden definido.
      await tester.tap(find.byKey(const ValueKey('playlist-play')));
      await tester.pumpAndSettle();
      expect(harness.playback.lastOrigin, PlaybackOrigin.playlist);
      expect(harness.playback.lastQueue!.map((t) => t.title).toList(), [
        'Pista 03',
        'Pista 01',
      ]);
      expect(harness.playback.lastStartIndex, 0);
      expect(harness.playback.lastPlaylistId, isNotNull);

      // Tocar una canción concreta de la playlist empieza por ella.
      await tester.tap(find.byKey(ValueKey('playlist-song-${songs[0].id}')));
      await tester.pumpAndSettle();
      expect(harness.playback.lastStartIndex, 1);
      expect(harness.playback.lastOrigin, PlaybackOrigin.playlist);

      // Quitar una canción.
      await tester.tap(find.byKey(ValueKey('playlist-remove-${songs[2].id}')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey('playlist-song-${songs[2].id}')),
        findsNothing,
      );
      expect(
        find.byKey(ValueKey('playlist-song-${songs[0].id}')),
        findsOneWidget,
      );
      expect(find.text('1 canción'), findsOneWidget);

      // Renombrar desde el menú de la playlist.
      await tester.tap(find.byIcon(LucideIcons.moreVertical).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar nombre'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('playlist-name-field')),
        'Nueva',
      );
      await tester.tap(find.byKey(const ValueKey('playlist-name-confirm')));
      await tester.pumpAndSettle();
      expect(find.text('Nueva'), findsOneWidget);

      // Eliminar la playlist: vuelve al listado y las canciones siguen ahí.
      await tester.tap(find.byIcon(LucideIcons.moreVertical).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eliminar playlist'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('playlist-delete-confirm')));
      await tester.pumpAndSettle();

      expect(find.text('Sin playlists'), findsOneWidget);
      expect(await harness.db.songsDao.countAvailable(), 3);
      expect(await harness.db.playlistsDao.countPlaylists(), 0);
    },
  );

  testWidgets('nombre vacío no crea la playlist y muestra error', (
    tester,
  ) async {
    final harness = await pumpBloom(
      tester,
      songs: sampleScannedSongs(count: 1),
    );
    await _openPlaylists(tester);
    await tester.tap(find.text('Crear playlist').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('playlist-name-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Escribe un nombre para la playlist.'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(await harness.db.playlistsDao.countPlaylists(), 0);
  });

  testWidgets('límite de dos playlists fijadas desde la interfaz', (
    tester,
  ) async {
    final harness = await pumpBloom(
      tester,
      songs: sampleScannedSongs(count: 1),
    );
    final repo = DriftPlaylistRepository(harness.db);
    final p1 = await repo.createPlaylist('Uno');
    final p2 = await repo.createPlaylist('Dos');
    final p3 = await repo.createPlaylist('Tres');
    await repo.pinPlaylist(p1);
    await repo.pinPlaylist(p2);
    await tester.pumpAndSettle();

    await _openPlaylists(tester);
    expect(find.textContaining('Fijada'), findsNWidgets(2));

    // La tercera no se fija: aviso visible y nada desfijado en silencio.
    await tester.tap(find.byKey(ValueKey('playlist-menu-$p3')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fijar playlist'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Solo puedes fijar 2 playlists'),
      findsOneWidget,
    );
    expect((await repo.getPlaylist(p1))!.isPinned, isTrue);
    expect((await repo.getPlaylist(p2))!.isPinned, isTrue);
    expect((await repo.getPlaylist(p3))!.isPinned, isFalse);

    // Desfijar una libera el hueco para la tercera.
    await tester.tap(find.byKey(ValueKey('playlist-menu-$p1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dejar de fijar'));
    await tester.pumpAndSettle();
    expect((await repo.getPlaylist(p1))!.isPinned, isFalse);

    await tester.tap(find.byKey(ValueKey('playlist-menu-$p3')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fijar playlist'));
    await tester.pumpAndSettle();
    expect((await repo.getPlaylist(p3))!.isPinned, isTrue);
    expect((await repo.getPlaylist(p2))!.isPinned, isTrue);
    expect((await repo.getPlaylist(p1))!.isPinned, isFalse);

    // Las fijadas aparecen primero en la lista.
    final ordered = await repo.getPlaylists();
    expect(ordered.take(2).every((p) => p.isPinned), isTrue);
    expect(ordered.last.id, p1);
  });

  testWidgets('Inicio muestra más escuchadas reales y reproduce desde ahí', (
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

    Future<void> play({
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

    // Pista 02 con 3 reproducciones; canción 3 reproducida desde la playlist
    // 3 veces; Pista 01 una vez.
    await play(songId: songs[1].id, at: 100);
    await play(songId: songs[1].id, at: 200);
    await play(songId: songs[1].id, at: 300);
    await play(songId: songs[0].id, at: 400);
    for (var i = 0; i < 3; i++) {
      await play(songId: songs[3].id, playlist: playlistId, at: 500 + i);
    }
    await tester.pumpAndSettle();

    // Aparece la playlist en Más escuchadas con su nombre real.
    expect(find.text('Top playlist'), findsOneWidget);
    expect(find.text('1 canción'), findsOneWidget);

    await tester.tap(find.text('Top playlist'));
    await tester.pumpAndSettle();
    expect(harness.playback.lastOrigin, PlaybackOrigin.home);
    expect(harness.playback.lastPlaylistId, playlistId);
    expect(harness.playback.lastQueue!.single.title, 'Pista 04');

    // Tocar una canción de Más escuchadas actualiza la cola con las canciones
    // del ranking y origen Inicio.
    await tester.tap(find.text('Pista 02').first);
    await tester.pumpAndSettle();
    expect(harness.playback.lastOrigin, PlaybackOrigin.home);
    expect(harness.playback.lastQueue!.map((t) => t.title).toList(), [
      'Pista 04',
      'Pista 02',
      'Pista 01',
    ]);
    expect(harness.playback.lastStartIndex, 1);
  });
}
