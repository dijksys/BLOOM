import 'package:bloom/database/bloom_database.dart';
import 'package:bloom/features/playlists/data/drift_playlist_repository.dart';
import 'package:bloom/features/search/data/drift_search_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

void main() {
  late BloomDatabase db;
  late DriftPlaylistRepository playlists;
  late DriftSearchRepository repo;

  setUp(() async {
    db = memoryDatabase();
    playlists = DriftPlaylistRepository(db);
    repo = DriftSearchRepository(db, playlists);

    final queen1 = await insertTestSong(
      db,
      sourceId: '1',
      title: 'Bohemian Rhapsody',
      artist: 'Queen',
      album: 'A Night at the Opera',
    );
    await insertTestSong(
      db,
      sourceId: '2',
      title: 'Another One Bites the Dust',
      artist: 'Queen',
    );
    await insertTestSong(db, sourceId: '3', title: '100% Pure', artist: 'A_B');
    await insertTestSong(
      db,
      sourceId: '4',
      title: 'No disponible',
      artist: 'Queen',
      isAvailable: false,
    );
    final playlistId = await playlists.createPlaylist('Queen Essentials');
    await playlists.addSongs(playlistId, [queen1]);
  });

  tearDown(() => db.close());

  test('búsqueda vacía no devuelve resultados', () async {
    final results = await repo.search('   ');
    expect(results.isEmpty, isTrue);
    expect(results.songs, isEmpty);
    expect(results.playlists, isEmpty);
  });

  test('busca canciones por artista sin distinguir mayúsculas', () async {
    final results = await repo.search('QUEEN');
    expect(results.songs.map((s) => s.title).toList(), [
      'Another One Bites the Dust',
      'Bohemian Rhapsody',
    ]);
    expect(results.songs.any((s) => s.title == 'No disponible'), isFalse);
  });

  test('busca canciones por título y álbum', () async {
    expect((await repo.search('bohemian')).songs.single.artist, 'Queen');
    expect(
      (await repo.search('opera')).songs.single.title,
      'Bohemian Rhapsody',
    );
  });

  test('busca playlists e incluye su recuento de canciones', () async {
    final results = await repo.search('essentials');
    expect(results.playlists, hasLength(1));
    expect(results.playlists.single.name, 'Queen Essentials');
    expect(results.playlists.single.trackCount, 1);
  });

  test('devuelve canciones y playlists a la vez', () async {
    final results = await repo.search('queen');
    expect(results.songs, hasLength(2));
    expect(results.playlists, hasLength(1));
  });

  test('escapa comodines LIKE y no concatena SQL inseguro', () async {
    final percent = await repo.search('%');
    expect(percent.songs.map((s) => s.title).toList(), ['100% Pure']);

    final underscore = await repo.search('_');
    expect(underscore.songs.map((s) => s.artist).toSet(), {'A_B'});

    final quote = await repo.search("'; DROP TABLE songs; --");
    expect(quote.songs, isEmpty);
    expect(quote.playlists, isEmpty);
    // La tabla sigue intacta.
    expect((await db.songsDao.getAllSongs()), hasLength(4));
  });

  test('watchRecentSearches ordena por más reciente', () async {
    await repo.saveSearch('primera');
    await repo.saveSearch('segunda');
    final history = await repo.watchRecentSearches().first;
    expect(history.first.query, 'segunda');
    expect(history, hasLength(2));
  });

  test('no guarda búsquedas vacías ni duplicados consecutivos', () async {
    await repo.saveSearch('');
    await repo.saveSearch('   ');
    await repo.saveSearch('  jazz  ');
    await repo.saveSearch('jazz');
    await repo.saveSearch('rock');
    await repo.saveSearch('jazz');

    final history = await repo.watchRecentSearches().first;
    expect(history.map((e) => e.query).toList(), ['jazz', 'rock', 'jazz']);
  });

  test('elimina una entrada y limpia todo el historial', () async {
    await repo.saveSearch('uno');
    await repo.saveSearch('dos');
    var history = await repo.watchRecentSearches().first;
    final first = history.firstWhere((e) => e.query == 'uno');

    await repo.removeSearch(first.id);
    history = await repo.watchRecentSearches().first;
    expect(history.map((e) => e.query).toList(), ['dos']);

    await repo.clearHistory();
    history = await repo.watchRecentSearches().first;
    expect(history, isEmpty);
    // Limpiar el historial no afecta a canciones ni playlists.
    expect(await db.songsDao.countAvailable(), 3);
    expect(await db.playlistsDao.countPlaylists(), 1);
  });
}
