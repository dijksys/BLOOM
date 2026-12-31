import 'playlist.dart';

/// Contrato de persistencia y reglas de negocio de playlists.
abstract interface class PlaylistRepository {
  Stream<List<Playlist>> watchPlaylists();

  Future<List<Playlist>> getPlaylists();

  Future<Playlist?> getPlaylist(int id);

  Stream<List<PlaylistTrackEntry>> watchTracks(int playlistId);

  Future<List<PlaylistTrackEntry>> getTracks(int playlistId);

  /// Crea una playlist con nombre normalizado y devuelve su id.
  Future<int> createPlaylist(String name);

  Future<void> renamePlaylist(int id, String name);

  Future<void> deletePlaylist(int id);

  /// Fija la playlist o lanza [PinLimitReachedException] si ya hay dos.
  Future<void> pinPlaylist(int id);

  Future<void> unpinPlaylist(int id);

  Future<void> addSongs(int playlistId, List<int> songIds);

  Future<void> removeSong(int playlistId, int songId);
}
