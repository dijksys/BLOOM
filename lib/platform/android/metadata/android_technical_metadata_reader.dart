import '../../audio_technical_metadata_reader.dart';
import '../bridge/media_channel.dart';

/// Lee metadatos técnicos reales mediante MediaExtractor/MediaMetadataRetriever
/// y análisis de cabeceras FLAC/WAV en Kotlin.
class AndroidAudioTechnicalMetadataReader
    implements AudioTechnicalMetadataReader {
  AndroidAudioTechnicalMetadataReader(this._channel);

  final MediaChannel _channel;

  @override
  Future<AudioTechnicalMetadata> read(String contentUri) async {
    try {
      final data = await _channel.technicalMetadata(contentUri);
      if (data == null) return AudioTechnicalMetadata.empty;

      int? integer(String key) {
        final value = data[key];
        if (value is int) return value;
        if (value is num) return value.toInt();
        return null;
      }

      String? text(String key) {
        final value = data[key];
        if (value is! String) return null;
        final trimmed = value.trim();
        return trimmed.isEmpty || trimmed == '<unknown>' ? null : trimmed;
      }

      final bitrate = integer('bitrateBps');
      final sampleRate = integer('sampleRateHz');
      final bitDepth = integer('bitDepth');
      final channels = integer('channels');
      return AudioTechnicalMetadata(
        codec: text('codec'),
        bitrateBps: bitrate != null && bitrate > 0 ? bitrate : null,
        sampleRateHz: sampleRate != null && sampleRate > 0 ? sampleRate : null,
        bitDepth: bitDepth != null && bitDepth > 0 ? bitDepth : null,
        channels: channels != null && channels > 0 ? channels : null,
      );
    } catch (_) {
      return AudioTechnicalMetadata.empty;
    }
  }
}
