import '../../music_library/domain/song.dart';

/// Modos de repetición del reproductor.
enum PlaybackRepeatMode { off, all, one }

/// Pantalla/módulo desde el que se inició la reproducción.
enum PlaybackOrigin { home, music, playlist, search }

/// Canción lista para reproducirse (instantánea de la biblioteca).
class PlaybackTrack {
  const PlaybackTrack({
    required this.songId,
    required this.contentUri,
    required this.title,
    required this.artist,
    this.album,
    this.fileName,
    this.durationMs,
    this.mimeType,
    this.codec,
    this.bitrateBps,
    this.sampleRateHz,
    this.bitDepth,
    this.channels,
    this.modifiedAt,
  });

  factory PlaybackTrack.fromSong(Song song) {
    return PlaybackTrack(
      songId: song.id,
      contentUri: song.contentUri,
      title: song.title,
      artist: song.artist,
      album: song.album,
      fileName: song.fileName,
      durationMs: song.durationMs,
      mimeType: song.mimeType,
      codec: song.codec,
      bitrateBps: song.bitrateBps,
      sampleRateHz: song.sampleRateHz,
      bitDepth: song.bitDepth,
      channels: song.channels,
      modifiedAt: song.modifiedAt,
    );
  }

  final int songId;
  final String contentUri;
  final String title;
  final String artist;
  final String? album;
  final String? fileName;
  final int? durationMs;
  final String? mimeType;
  final String? codec;
  final int? bitrateBps;
  final int? sampleRateHz;
  final int? bitDepth;
  final int? channels;
  final int? modifiedAt;

  Duration? get duration =>
      durationMs == null ? null : Duration(milliseconds: durationMs!);
}

/// Estado compartido del reproductor.
class PlaybackState {
  const PlaybackState({
    this.currentTrack,
    this.queue = const [],
    this.currentIndex = 0,
    this.playing = false,
    this.buffering = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.repeatMode = PlaybackRepeatMode.off,
    this.shuffleEnabled = false,
    this.origin,
    this.playlistId,
    this.errorMessage,
  });

  static const idle = PlaybackState();

  final PlaybackTrack? currentTrack;
  final List<PlaybackTrack> queue;
  final int currentIndex;
  final bool playing;
  final bool buffering;
  final Duration position;
  final Duration duration;
  final PlaybackRepeatMode repeatMode;
  final bool shuffleEnabled;
  final PlaybackOrigin? origin;
  final int? playlistId;
  final String? errorMessage;

  bool get hasTrack => currentTrack != null;

  bool get hasNext {
    if (queue.isEmpty) return false;
    if (repeatMode == PlaybackRepeatMode.all) return queue.length > 1;
    return currentIndex < queue.length - 1;
  }

  bool get hasPrevious {
    if (queue.isEmpty) return false;
    if (repeatMode == PlaybackRepeatMode.all) return queue.length > 1;
    return currentIndex > 0;
  }

  PlaybackState copyWith({
    PlaybackTrack? currentTrack,
    bool clearCurrentTrack = false,
    List<PlaybackTrack>? queue,
    int? currentIndex,
    bool? playing,
    bool? buffering,
    Duration? position,
    Duration? duration,
    PlaybackRepeatMode? repeatMode,
    bool? shuffleEnabled,
    PlaybackOrigin? origin,
    int? playlistId,
    bool clearPlaylistId = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PlaybackState(
      currentTrack: clearCurrentTrack
          ? null
          : currentTrack ?? this.currentTrack,
      queue: queue ?? this.queue,
      currentIndex: currentIndex ?? this.currentIndex,
      playing: playing ?? this.playing,
      buffering: buffering ?? this.buffering,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      repeatMode: repeatMode ?? this.repeatMode,
      shuffleEnabled: shuffleEnabled ?? this.shuffleEnabled,
      origin: origin ?? this.origin,
      playlistId: clearPlaylistId ? null : playlistId ?? this.playlistId,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }
}

/// Contrato único de reproducción consumido por toda la interfaz.
abstract interface class PlaybackController {
  PlaybackState get state;

  Stream<PlaybackState> get stateStream;

  /// Carga preferencias y la última sesión persistida (sin reproducir).
  Future<void> initialize();

  /// Reemplaza la cola y empieza a reproducir desde [startIndex].
  Future<void> playQueue(
    List<PlaybackTrack> tracks, {
    int startIndex = 0,
    required PlaybackOrigin origin,
    int? playlistId,
  });

  Future<void> play();

  Future<void> pause();

  Future<void> togglePlayPause();

  Future<void> next();

  Future<void> previous();

  Future<void> seek(Duration position);

  Future<void> setRepeat(PlaybackRepeatMode mode);

  Future<void> cycleRepeat();

  Future<void> setShuffle(bool enabled);

  Future<void> toggleShuffle();

  Future<void> dispose();
}
