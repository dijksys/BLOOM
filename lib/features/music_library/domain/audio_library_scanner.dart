import '../../../core/constants/app_constants.dart';
import '../../../platform/android/audio_library/device_audio_library.dart';
import '../../../platform/audio_technical_metadata_reader.dart';
import '../../settings/domain/preferences_repository.dart';
import 'music_library_repository.dart';
import 'song.dart';

/// Escanea la biblioteca del dispositivo y la sincroniza con SQLite.
///
/// Es incremental: reutiliza los metadatos técnicos de canciones que no han
/// cambiado y solo analiza las nuevas o modificadas.
class AudioLibraryScanner {
  AudioLibraryScanner({
    required DeviceAudioLibrary deviceLibrary,
    required MusicLibraryRepository repository,
    required AudioTechnicalMetadataReader metadataReader,
    required PreferencesRepository preferences,
  }) : _deviceLibrary = deviceLibrary,
       _repository = repository,
       _metadataReader = metadataReader,
       _preferences = preferences;

  final DeviceAudioLibrary _deviceLibrary;
  final MusicLibraryRepository _repository;
  final AudioTechnicalMetadataReader _metadataReader;
  final PreferencesRepository _preferences;

  Future<LibraryScanSummary> scan() async {
    final scanned = await _deviceLibrary.scanAudio();
    final existing = await _repository.getAllSongs();
    final bySourceId = {for (final song in existing) song.sourceId: song};

    final enriched = <ScannedSong>[];
    for (final item in scanned) {
      final previous = bySourceId[item.sourceId];
      final unchanged =
          previous != null &&
          previous.isAvailable &&
          previous.modifiedAt == item.modifiedAt &&
          previous.fileSize == item.fileSize &&
          _hasTechnicalData(previous);

      if (unchanged) {
        enriched.add(_withTechnical(item, previous));
      } else {
        final meta = await _metadataReader.read(item.contentUri);
        enriched.add(
          ScannedSong(
            sourceId: item.sourceId,
            contentUri: item.contentUri,
            title: item.title,
            artist: item.artist,
            album: item.album,
            albumArtist: item.albumArtist,
            fileName: item.fileName,
            durationMs: item.durationMs,
            mimeType: item.mimeType,
            codec: meta.codec,
            bitrateBps: meta.bitrateBps,
            sampleRateHz: meta.sampleRateHz,
            bitDepth: meta.bitDepth,
            channels: meta.channels,
            fileSize: item.fileSize,
            modifiedAt: item.modifiedAt,
            albumArtUri: item.albumArtUri,
          ),
        );
      }
    }

    final now = DateTime.now();
    final summary = await _repository.applyScan(enriched, scannedAt: now);
    await _preferences.setValue(
      AppConstants.prefLibraryLastUpdated,
      now.millisecondsSinceEpoch.toString(),
    );
    return summary;
  }

  bool _hasTechnicalData(Song song) {
    return song.codec != null ||
        song.bitrateBps != null ||
        song.sampleRateHz != null ||
        song.bitDepth != null ||
        song.channels != null;
  }

  ScannedSong _withTechnical(ScannedSong item, Song previous) {
    return ScannedSong(
      sourceId: item.sourceId,
      contentUri: item.contentUri,
      title: item.title,
      artist: item.artist,
      album: item.album,
      albumArtist: item.albumArtist,
      fileName: item.fileName,
      durationMs: item.durationMs,
      mimeType: item.mimeType ?? previous.mimeType,
      codec: previous.codec,
      bitrateBps: previous.bitrateBps,
      sampleRateHz: previous.sampleRateHz,
      bitDepth: previous.bitDepth,
      channels: previous.channels,
      fileSize: item.fileSize,
      modifiedAt: item.modifiedAt,
      albumArtUri: item.albumArtUri,
    );
  }
}
