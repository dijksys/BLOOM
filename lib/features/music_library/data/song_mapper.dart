import '../../../database/bloom_database.dart';
import '../domain/song.dart';

/// Convierte una fila de Drift en la entidad de dominio [Song].
Song songFromRow(SongRow row) {
  return Song(
    id: row.id,
    sourceId: row.sourceId,
    contentUri: row.contentUri,
    title: row.title,
    artist: row.artist,
    album: row.album,
    albumArtist: row.albumArtist,
    fileName: row.fileName,
    durationMs: row.durationMs,
    mimeType: row.mimeType,
    codec: row.codec,
    bitrateBps: row.bitrateBps,
    sampleRateHz: row.sampleRateHz,
    bitDepth: row.bitDepth,
    channels: row.channels,
    fileSize: row.fileSize,
    modifiedAt: row.modifiedAt,
    albumArtUri: row.albumArtUri,
    playCount: row.playCount,
    lastPlayedAt: row.lastPlayedAt,
    isAvailable: row.isAvailable,
  );
}
