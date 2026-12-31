/// Canción indexada en la biblioteca local.
///
/// `id` es la identidad persistente; `sourceId` y `contentUri` son la
/// referencia actual a MediaStore y pueden cambiar tras un reescaneo.
class Song {
  const Song({
    required this.id,
    required this.sourceId,
    required this.contentUri,
    required this.title,
    required this.artist,
    this.album,
    this.albumArtist,
    this.fileName,
    this.durationMs,
    this.mimeType,
    this.codec,
    this.bitrateBps,
    this.sampleRateHz,
    this.bitDepth,
    this.channels,
    this.fileSize,
    this.modifiedAt,
    this.albumArtUri,
    this.playCount = 0,
    this.lastPlayedAt,
    this.isAvailable = true,
  });

  final int id;
  final String sourceId;
  final String contentUri;
  final String title;
  final String artist;
  final String? album;
  final String? albumArtist;
  final String? fileName;
  final int? durationMs;
  final String? mimeType;
  final String? codec;
  final int? bitrateBps;
  final int? sampleRateHz;
  final int? bitDepth;
  final int? channels;
  final int? fileSize;
  final int? modifiedAt;
  final String? albumArtUri;
  final int playCount;
  final int? lastPlayedAt;
  final bool isAvailable;

  Duration? get duration =>
      durationMs == null ? null : Duration(milliseconds: durationMs!);
}

/// Clave de caché de portada: cambia si el archivo se modifica.
String artworkCacheKey(int songId, int? modifiedAt) =>
    '${songId}_${modifiedAt ?? 0}';

/// Datos de una canción descubierta en el dispositivo, ya normalizados.
class ScannedSong {
  const ScannedSong({
    required this.sourceId,
    required this.contentUri,
    required this.title,
    required this.artist,
    this.album,
    this.albumArtist,
    this.fileName,
    this.durationMs,
    this.mimeType,
    this.codec,
    this.bitrateBps,
    this.sampleRateHz,
    this.bitDepth,
    this.channels,
    this.fileSize,
    this.modifiedAt,
    this.albumArtUri,
  });

  final String sourceId;
  final String contentUri;
  final String title;
  final String artist;
  final String? album;
  final String? albumArtist;
  final String? fileName;
  final int? durationMs;
  final String? mimeType;
  final String? codec;
  final int? bitrateBps;
  final int? sampleRateHz;
  final int? bitDepth;
  final int? channels;
  final int? fileSize;
  final int? modifiedAt;
  final String? albumArtUri;
}

/// Resultado de un escaneo de la biblioteca.
class LibraryScanSummary {
  const LibraryScanSummary({
    required this.totalFound,
    required this.added,
    required this.updated,
    required this.removed,
    required this.scannedAt,
  });

  final int totalFound;
  final int added;
  final int updated;
  final int removed;
  final DateTime scannedAt;
}
