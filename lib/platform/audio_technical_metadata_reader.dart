/// Metadatos técnicos verificados de un archivo de audio.
///
/// Cualquier campo no verificable debe llegar como `null`; nunca se rellenan
/// valores por defecto.
class AudioTechnicalMetadata {
  const AudioTechnicalMetadata({
    this.codec,
    this.bitrateBps,
    this.sampleRateHz,
    this.bitDepth,
    this.channels,
  });

  static const empty = AudioTechnicalMetadata();

  /// MIME del códec de audio (p. ej. `audio/flac`, `audio/mpeg`).
  final String? codec;
  final int? bitrateBps;
  final int? sampleRateHz;
  final int? bitDepth;
  final int? channels;
}

/// Interfaz independiente para leer información técnica de un audio.
///
/// Permite sustituir la implementación nativa sin tocar la interfaz gráfica
/// ni los módulos que consumen sus resultados.
abstract interface class AudioTechnicalMetadataReader {
  Future<AudioTechnicalMetadata> read(String contentUri);
}
