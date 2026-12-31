import 'package:bloom/features/player/domain/audio_format_info.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AudioFormatInfo.describe', () {
    test('FLAC sin pérdida con frecuencia y profundidad reales', () {
      expect(
        AudioFormatInfo.describe(
          codec: 'audio/flac',
          mimeType: 'audio/flac',
          sampleRateHz: 44100,
          bitDepth: 16,
          bitrateBps: 900000,
        ),
        'FLAC · 44.1 kHz · 16-bit',
      );
      expect(
        AudioFormatInfo.describe(
          codec: 'audio/flac',
          sampleRateHz: 96000,
          bitDepth: 24,
        ),
        'FLAC · 96 kHz · 24-bit',
      );
    });

    test('MP3 con bitrate real y sin profundidad de bits', () {
      expect(
        AudioFormatInfo.describe(
          codec: 'audio/mpeg',
          mimeType: 'audio/mpeg',
          sampleRateHz: 44100,
          bitrateBps: 320000,
        ),
        'MP3 · 320 kbps',
      );
    });

    test('AAC con bitrate real', () {
      expect(
        AudioFormatInfo.describe(
          codec: 'audio/mp4a-latm',
          mimeType: 'audio/mp4',
          fileName: 'tema.m4a',
          bitrateBps: 256000,
          sampleRateHz: 44100,
        ),
        'AAC · 256 kbps',
      );
    });

    test('WAV con frecuencia y profundidad reales', () {
      expect(
        AudioFormatInfo.describe(
          codec: 'audio/raw',
          mimeType: 'audio/x-wav',
          fileName: 'tema.wav',
          sampleRateHz: 48000,
          bitDepth: 16,
          bitrateBps: 1536000,
        ),
        'WAV · 48 kHz · 16-bit',
      );
    });

    test('omite campos no disponibles en lugar de inventarlos', () {
      expect(
        AudioFormatInfo.describe(codec: 'audio/mpeg', fileName: 'tema.mp3'),
        'MP3',
      );
      expect(
        AudioFormatInfo.describe(
          codec: 'audio/mpeg',
          bitrateBps: 192000,
          sampleRateHz: null,
          bitDepth: null,
        ),
        'MP3 · 192 kbps',
      );
    });

    test('MP3 sin bitrate pero con frecuencia muestra la frecuencia', () {
      expect(
        AudioFormatInfo.describe(codec: 'audio/mpeg', sampleRateHz: 44100),
        'MP3 · 44.1 kHz',
      );
    });

    test('información no disponible cuando no hay datos verificables', () {
      expect(AudioFormatInfo.describe(), isNull);
      expect(AudioFormatInfo.describe(codec: null, mimeType: null), isNull);
    });

    test('formato desconocido con bitrate muestra solo el bitrate', () {
      expect(
        AudioFormatInfo.describe(
          mimeType: 'audio/x-desconocido',
          bitrateBps: 128000,
        ),
        '128 kbps',
      );
    });

    test('no etiqueta SBC como calidad de una canción', () {
      expect(
        AudioFormatInfo.formatLabel(codec: 'SBC', mimeType: 'audio/sbc'),
        isNull,
      );
    });

    test('detecta Opus y formato por extensión', () {
      expect(
        AudioFormatInfo.describe(codec: 'audio/opus', fileName: 'a.opus'),
        'Opus',
      );
      expect(AudioFormatInfo.formatLabel(fileName: 'cancion.flac'), 'FLAC');
      expect(
        AudioFormatInfo.formatLabel(fileName: 'cancion.ogg'),
        'OGG Vorbis',
      );
    });

    test('formato de frecuencia', () {
      expect(AudioFormatInfo.formatSampleRate(44100), '44.1 kHz');
      expect(AudioFormatInfo.formatSampleRate(48000), '48 kHz');
    });
  });
}
