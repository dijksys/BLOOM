/// Presentación de la información técnica real de una pista.
///
/// Solo se muestran valores verificados; los campos nulos se omiten y nunca se
/// inventan bitrate, frecuencia de muestreo ni profundidad de bits.
abstract final class AudioFormatInfo {
  static String? describe({
    String? mimeType,
    String? codec,
    String? fileName,
    int? bitrateBps,
    int? sampleRateHz,
    int? bitDepth,
  }) {
    final format = formatLabel(
      mimeType: mimeType,
      codec: codec,
      fileName: fileName,
    );
    final lossless = _isLossless(format, codec, mimeType) || bitDepth != null;
    final parts = <String>[];

    if (format != null) parts.add(format);

    if (sampleRateHz != null && sampleRateHz > 0) {
      final showSampleRate = lossless || bitrateBps == null || bitrateBps <= 0;
      if (showSampleRate) parts.add(formatSampleRate(sampleRateHz));
    }
    if (bitDepth != null && bitDepth > 0) {
      parts.add('$bitDepth-bit');
    }
    if (!lossless && bitrateBps != null && bitrateBps > 0) {
      parts.add('${(bitrateBps / 1000).round()} kbps');
    }

    if (parts.isEmpty) return null;
    return parts.join(' · ');
  }

  /// Etiqueta del formato del archivo a partir de códec, MIME y extensión.
  static String? formatLabel({
    String? mimeType,
    String? codec,
    String? fileName,
  }) {
    final codecLower = (codec ?? '').toLowerCase();
    final mimeLower = (mimeType ?? '').toLowerCase();
    final ext = _extension(fileName);

    bool has(String value, String needle) => value.contains(needle);

    if (has(codecLower, 'flac') || has(mimeLower, 'flac') || ext == 'flac') {
      return 'FLAC';
    }
    if (has(codecLower, 'alac')) return 'ALAC';
    if (has(codecLower, 'opus') || has(mimeLower, 'opus') || ext == 'opus') {
      return 'Opus';
    }
    if (has(codecLower, 'vorbis') || ext == 'ogg' || ext == 'oga') {
      return 'OGG Vorbis';
    }
    if (has(codecLower, 'mpeg') ||
        has(mimeLower, 'mpeg') ||
        ext == 'mp3' ||
        codecLower == 'mp3') {
      return 'MP3';
    }
    if (has(codecLower, 'mp4a') ||
        has(mimeLower, 'mp4') ||
        has(mimeLower, 'aac') ||
        ext == 'm4a' ||
        ext == 'aac' ||
        ext == 'mp4') {
      return 'AAC';
    }
    if (has(codecLower, 'raw') ||
        has(codecLower, 'pcm') ||
        has(mimeLower, 'wav') ||
        ext == 'wav' ||
        ext == 'wave') {
      return 'WAV';
    }
    if (has(mimeLower, 'ogg') || ext == 'ogg') return 'OGG';
    if (has(mimeLower, 'amr') || ext == 'amr') return 'AMR';
    if (has(mimeLower, 'midi') || ext == 'mid' || ext == 'midi') return 'MIDI';
    if (has(mimeLower, 'webm') || ext == 'webm') return 'WEBM';
    return null;
  }

  static String formatSampleRate(int sampleRateHz) {
    final khz = sampleRateHz / 1000;
    final text = khz == khz.roundToDouble()
        ? khz.round().toString()
        : khz.toStringAsFixed(1);
    return '$text kHz';
  }

  static String? _extension(String? fileName) {
    if (fileName == null) return null;
    final dot = fileName.lastIndexOf('.');
    if (dot < 0 || dot == fileName.length - 1) return null;
    return fileName.substring(dot + 1).toLowerCase();
  }

  static bool _isLossless(String? format, String? codec, String? mimeType) {
    if (format == 'FLAC' || format == 'WAV' || format == 'ALAC') return true;
    final raw = '${codec ?? ''} ${mimeType ?? ''}'.toLowerCase();
    return raw.contains('flac') || raw.contains('raw') || raw.contains('pcm');
  }
}
