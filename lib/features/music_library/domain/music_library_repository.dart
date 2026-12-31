import 'song.dart';

/// Contrato de acceso a la biblioteca musical persistida.
abstract interface class MusicLibraryRepository {
  /// Canciones disponibles ordenadas por título y artista.
  Stream<List<Song>> watchAvailableSongs();

  /// Igual que [watchAvailableSongs] pero limitada a [limit] elementos.
  Stream<List<Song>> watchAvailableSongsLimited(int limit);

  Future<List<Song>> getAvailableSongs();

  /// Incluye canciones no disponibles para conservar identidad y estadísticas.
  Future<List<Song>> getAllSongs();

  Future<Song?> getSongById(int id);

  Future<List<Song>> getSongsByIds(List<int> ids);

  Stream<int> watchAvailableCount();

  /// Aplica el resultado de un escaneo de forma transaccional.
  ///
  /// Conserva `id`, `playCount` y `lastPlayedAt`; marca como no disponibles
  /// las canciones que ya no aparecen en el dispositivo.
  Future<LibraryScanSummary> applyScan(
    List<ScannedSong> scanned, {
    required DateTime scannedAt,
  });
}
