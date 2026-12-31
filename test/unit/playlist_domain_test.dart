import 'package:bloom/core/errors/app_exceptions.dart';
import 'package:bloom/features/playlists/domain/playlist.dart';
import 'package:flutter_test/flutter_test.dart';

Playlist _playlist({
  required int id,
  String name = 'Playlist',
  bool pinned = false,
  int? pinnedPosition,
  required DateTime updatedAt,
}) {
  return Playlist(
    id: id,
    name: name,
    createdAt: DateTime(2026),
    updatedAt: updatedAt,
    isPinned: pinned,
    pinnedPosition: pinnedPosition,
  );
}

void main() {
  test('normaliza el nombre eliminando espacios externos', () {
    expect(normalizePlaylistName('  Road trip  '), 'Road trip');
  });

  test('rechaza nombres vacíos o solo con espacios', () {
    expect(
      () => normalizePlaylistName(''),
      throwsA(isA<InvalidPlaylistNameException>()),
    );
    expect(
      () => normalizePlaylistName('   '),
      throwsA(isA<InvalidPlaylistNameException>()),
    );
  });

  test('ordenar: fijadas primero por pinnedPosition', () {
    final base = DateTime(2026, 1, 1);
    final result = sortPlaylists([
      _playlist(
        id: 1,
        name: 'Reciente',
        updatedAt: base.add(const Duration(days: 3)),
      ),
      _playlist(
        id: 2,
        name: 'Fijada B',
        pinned: true,
        pinnedPosition: 1,
        updatedAt: base,
      ),
      _playlist(
        id: 3,
        name: 'Fijada A',
        pinned: true,
        pinnedPosition: 0,
        updatedAt: base,
      ),
      _playlist(
        id: 4,
        name: 'Antigua',
        updatedAt: base.add(const Duration(days: 1)),
      ),
    ]);
    expect(result.map((p) => p.name), [
      'Fijada A',
      'Fijada B',
      'Reciente',
      'Antigua',
    ]);
  });

  test('ordenar: no fijadas por última modificación descendente', () {
    final base = DateTime(2026, 1, 1);
    final result = sortPlaylists([
      _playlist(id: 1, name: 'Vieja', updatedAt: base),
      _playlist(
        id: 2,
        name: 'Nueva',
        updatedAt: base.add(const Duration(hours: 5)),
      ),
    ]);
    expect(result.map((p) => p.name), ['Nueva', 'Vieja']);
  });

  test('ordenar mantiene el nombre como desempate', () {
    final same = DateTime(2026, 1, 1);
    final result = sortPlaylists([
      _playlist(id: 1, name: 'Zeta', updatedAt: same),
      _playlist(id: 2, name: 'Alfa', updatedAt: same),
    ]);
    expect(result.map((p) => p.name), ['Alfa', 'Zeta']);
  });
}
