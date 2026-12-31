import 'package:bloom/features/home/domain/home_repository.dart';
import 'package:bloom/features/home/domain/popularity_service.dart';
import 'package:bloom/features/music_library/domain/song.dart';
import 'package:bloom/features/playlists/domain/playlist.dart';
import 'package:flutter_test/flutter_test.dart';

Song _song(int id, String title, {int playCount = 0, int? lastPlayedAt}) {
  return Song(
    id: id,
    sourceId: '$id',
    contentUri: 'content://media/$id',
    title: title,
    artist: 'Artista $id',
    playCount: playCount,
    lastPlayedAt: lastPlayedAt,
  );
}

Playlist _playlist(int id, String name) {
  final date = DateTime.fromMillisecondsSinceEpoch(1000);
  return Playlist(
    id: id,
    name: name,
    createdAt: date,
    updatedAt: date,
    isPinned: false,
  );
}

TopSongItem _topSong(int id, String title, int playCount, [int? lastPlayed]) {
  return TopSongItem(
    song: _song(id, title, playCount: playCount, lastPlayedAt: lastPlayed),
    lastPlayedAt: lastPlayed,
  );
}

void main() {
  const service = PopularityService();

  test('ordena por reproducciones válidas descendente', () {
    final ranked = service.rank([
      _topSong(1, 'A', 2),
      _topSong(2, 'B', 5),
      _topSong(3, 'C', 3),
    ]);
    expect(ranked.map((item) => item.title), ['B', 'C', 'A']);
  });

  test('excluye elementos sin reproducciones registradas', () {
    final ranked = service.rank([
      _topSong(1, 'Sin reproducciones', 0),
      _topSong(2, 'Con una', 1),
    ]);
    expect(ranked.map((item) => item.title), ['Con una']);
  });

  test('desempata por última reproducción más reciente', () {
    final ranked = service.rank([
      _topSong(1, 'Antigua', 3, 100),
      _topSong(2, 'Reciente', 3, 900),
      _topSong(3, 'Media', 3, 500),
    ]);
    expect(ranked.map((item) => item.title), ['Reciente', 'Media', 'Antigua']);
  });

  test('limita a seis elementos', () {
    final items = [for (var i = 1; i <= 9; i++) _topSong(i, 'Pista $i', i)];
    final ranked = service.rank(items);
    expect(ranked, hasLength(6));
    expect(ranked.map((item) => item.title), [
      'Pista 9',
      'Pista 8',
      'Pista 7',
      'Pista 6',
      'Pista 5',
      'Pista 4',
    ]);
  });

  test('mezcla canciones y playlists según sus reproducciones reales', () {
    final ranked = service.rank([
      _topSong(1, 'Canción', 2, 200),
      TopPlaylistItem(
        playlist: _playlist(10, 'Playlist top'),
        playCount: 4,
        lastPlayedAt: 100,
      ),
    ]);
    expect(ranked, hasLength(2));
    expect(ranked.first, isA<TopPlaylistItem>());
    expect(ranked.last, isA<TopSongItem>());
  });

  test('devuelve solo los disponibles cuando hay menos de seis', () {
    final ranked = service.rank([_topSong(1, 'Única', 1, 10)]);
    expect(ranked, hasLength(1));
  });

  test('orden determinista ante empate total', () {
    final ranked = service.rank([
      _topSong(2, 'Misma', 1, 10),
      _topSong(1, 'Misma', 1, 10),
    ]);
    expect((ranked.first as TopSongItem).song.id, 1);
  });
}
