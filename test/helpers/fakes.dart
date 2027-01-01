import 'dart:async';

import 'package:bloom/database/bloom_database.dart';
import 'package:bloom/features/music_library/domain/song.dart';
import 'package:bloom/features/player/domain/playback_state.dart';
import 'package:bloom/features/player/domain/playback_stats_recorder.dart';
import 'package:bloom/platform/android/audio_library/device_audio_library.dart';
import 'package:bloom/platform/audio_technical_metadata_reader.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';

/// Base de datos en memoria para pruebas.
BloomDatabase memoryDatabase() => BloomDatabase(NativeDatabase.memory());

/// Inserta una canción de prueba y devuelve su id.
Future<int> insertTestSong(
  BloomDatabase db, {
  String sourceId = '1',
  String contentUri = 'content://media/external/audio/media/1',
  String title = 'Canción',
  String artist = 'Artista',
  String? album,
  int? durationMs = 180000,
  String? mimeType = 'audio/mpeg',
  String? codec,
  int? bitrateBps,
  int? sampleRateHz,
  int? bitDepth,
  int? channels,
  int? fileSize = 1000,
  int? modifiedAt = 1000,
  String? fileName,
  bool isAvailable = true,
}) {
  return db.songsDao.insertSong(
    SongsCompanion.insert(
      sourceId: sourceId,
      contentUri: contentUri,
      title: title,
      artist: artist,
      album: Value(album),
      durationMs: Value(durationMs),
      mimeType: Value(mimeType),
      codec: Value(codec),
      bitrateBps: Value(bitrateBps),
      sampleRateHz: Value(sampleRateHz),
      bitDepth: Value(bitDepth),
      channels: Value(channels),
      fileSize: Value(fileSize),
      modifiedAt: Value(modifiedAt),
      fileName: Value(fileName),
      isAvailable: Value(isAvailable),
    ),
  );
}

/// Reproductor simulado: registra llamadas y emite estados reales en memoria.
class FakePlaybackController implements PlaybackController {
  FakePlaybackController([PlaybackState? initial])
    : _state = initial ?? PlaybackState.idle;

  PlaybackState _state;
  final StreamController<PlaybackState> _controller =
      StreamController<PlaybackState>.broadcast();

  final List<String> calls = [];
  List<PlaybackTrack>? lastQueue;
  int? lastStartIndex;
  PlaybackOrigin? lastOrigin;
  int? lastPlaylistId;
  Duration? lastSeek;

  @override
  PlaybackState get state => _state;

  @override
  Stream<PlaybackState> get stateStream => _controller.stream;

  void emit(PlaybackState next) {
    _state = next;
    if (!_controller.isClosed) _controller.add(next);
  }

  @override
  Future<void> initialize() async {
    calls.add('initialize');
  }

  @override
  Future<void> playQueue(
    List<PlaybackTrack> tracks, {
    int startIndex = 0,
    required PlaybackOrigin origin,
    int? playlistId,
  }) async {
    calls.add('playQueue');
    lastQueue = List.of(tracks);
    lastStartIndex = startIndex;
    lastOrigin = origin;
    lastPlaylistId = playlistId;
    final index = startIndex.clamp(0, tracks.length - 1);
    emit(
      PlaybackState(
        currentTrack: tracks[index],
        queue: List.of(tracks),
        currentIndex: index,
        playing: true,
        duration: tracks[index].duration ?? Duration.zero,
        repeatMode: _state.repeatMode,
        shuffleEnabled: _state.shuffleEnabled,
        origin: origin,
        playlistId: playlistId,
      ),
    );
  }

  @override
  Future<void> play() async {
    calls.add('play');
    emit(_state.copyWith(playing: true));
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    emit(_state.copyWith(playing: false));
  }

  @override
  Future<void> togglePlayPause() async {
    calls.add('togglePlayPause');
    if (_state.playing) {
      await pause();
    } else {
      await play();
    }
  }

  @override
  Future<void> next() async {
    calls.add('next');
    final queue = _state.queue;
    if (queue.isEmpty) return;
    final index = (_state.currentIndex + 1) % queue.length;
    emit(
      _state.copyWith(
        currentTrack: queue[index],
        currentIndex: index,
        position: Duration.zero,
        duration: queue[index].duration ?? Duration.zero,
      ),
    );
  }

  @override
  Future<void> previous() async {
    calls.add('previous');
    final queue = _state.queue;
    if (queue.isEmpty) return;
    final index = (_state.currentIndex - 1 + queue.length) % queue.length;
    emit(
      _state.copyWith(
        currentTrack: queue[index],
        currentIndex: index,
        position: Duration.zero,
        duration: queue[index].duration ?? Duration.zero,
      ),
    );
  }

  @override
  Future<void> seek(Duration position) async {
    calls.add('seek');
    lastSeek = position;
    emit(_state.copyWith(position: position));
  }

  @override
  Future<void> setRepeat(PlaybackRepeatMode mode) async {
    calls.add('setRepeat:${mode.name}');
    emit(_state.copyWith(repeatMode: mode));
  }

  @override
  Future<void> cycleRepeat() async {
    calls.add('cycleRepeat');
    final next = switch (_state.repeatMode) {
      PlaybackRepeatMode.off => PlaybackRepeatMode.all,
      PlaybackRepeatMode.all => PlaybackRepeatMode.one,
      PlaybackRepeatMode.one => PlaybackRepeatMode.off,
    };
    emit(_state.copyWith(repeatMode: next));
  }

  @override
  Future<void> setShuffle(bool enabled) async {
    calls.add('setShuffle:$enabled');
    emit(_state.copyWith(shuffleEnabled: enabled));
  }

  @override
  Future<void> toggleShuffle() async {
    calls.add('toggleShuffle');
    await setShuffle(!_state.shuffleEnabled);
  }

  @override
  Future<void> dispose() async {
    await _controller.close();
  }
}

/// Biblioteca del dispositivo simulada para permisos y escaneos.
class FakeDeviceAudioLibrary implements DeviceAudioLibrary {
  FakeDeviceAudioLibrary({
    this.permission = AudioPermissionStatus.granted,
    List<ScannedSong>? songs,
  }) : songs = songs ?? [];

  AudioPermissionStatus permission;
  List<ScannedSong> songs;
  Completer<List<ScannedSong>>? scanGate;
  int permissionRequests = 0;
  int scans = 0;
  int settingsOpened = 0;

  @override
  Future<AudioPermissionStatus> checkPermission() async => permission;

  @override
  Future<AudioPermissionStatus> requestPermission() async {
    permissionRequests++;
    return permission;
  }

  @override
  Future<void> openAppSettings() async {
    settingsOpened++;
  }

  @override
  Future<List<ScannedSong>> scanAudio() async {
    scans++;
    final gate = scanGate;
    if (gate != null) return gate.future;
    return songs;
  }

  @override
  Future<String?> loadArtwork({
    required String contentUri,
    required String cacheKey,
  }) async => null;
}

/// Lector de metadatos técnicos simulado (registra qué URIs se analizan).
class FakeMetadataReader implements AudioTechnicalMetadataReader {
  FakeMetadataReader({Map<String, AudioTechnicalMetadata>? metadata})
    : metadata = metadata ?? {};

  final Map<String, AudioTechnicalMetadata> metadata;
  final List<String> reads = [];

  @override
  Future<AudioTechnicalMetadata> read(String contentUri) async {
    reads.add(contentUri);
    return metadata[contentUri] ?? AudioTechnicalMetadata.empty;
  }
}

/// Registro de estadísticas en memoria para probar el tracker/handler.
class FakeStatsRecorder implements PlaybackStatsRecorder {
  int nextId = 1;
  final List<Map<String, Object?>> sessions = [];
  final List<Map<String, Object?>> updates = [];
  final List<Map<String, Object?>> validPlays = [];

  @override
  Future<int> startSession({
    required int songId,
    required int? playlistId,
    required DateTime startedAt,
  }) async {
    final id = nextId++;
    sessions.add({'id': id, 'songId': songId, 'playlistId': playlistId});
    return id;
  }

  @override
  Future<void> updateSession({
    required int sessionId,
    required int listenedMs,
    required bool completed,
  }) async {
    updates.add({
      'sessionId': sessionId,
      'listenedMs': listenedMs,
      'completed': completed,
    });
  }

  @override
  Future<void> recordValidPlay({
    required int sessionId,
    required int songId,
    required int listenedMs,
    required bool completed,
    required DateTime playedAt,
  }) async {
    validPlays.add({
      'sessionId': sessionId,
      'songId': songId,
      'listenedMs': listenedMs,
      'completed': completed,
    });
  }
}

class FakeTrackLoader implements PlaybackTrackLoader {
  FakeTrackLoader(this.tracks);

  final List<PlaybackTrack> tracks;

  @override
  Future<List<PlaybackTrack>> loadAvailableTracks(List<int> songIds) async {
    final byId = {for (final track in tracks) track.songId: track};
    return [
      for (final id in songIds)
        if (byId[id] != null) byId[id]!,
    ];
  }
}

/// Portadas simuladas: ninguna pista tiene portada en las pruebas.
class FakeArtworkProvider implements ArtworkProvider {
  @override
  Future<String?> artworkPath({
    required String contentUri,
    required String cacheKey,
  }) async => null;
}
