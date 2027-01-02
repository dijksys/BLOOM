import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:audio_service/audio_service.dart' as audio_service;
import 'package:audio_service/audio_service.dart'
    show
        AudioServiceRepeatMode,
        AudioServiceShuffleMode,
        AudioProcessingState,
        BaseAudioHandler,
        MediaAction,
        MediaItem,
        QueueHandler,
        SeekHandler;
import 'package:collection/collection.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

import '../../../core/constants/app_constants.dart';
import '../../../platform/android/audio_library/device_audio_library.dart';
import '../../../platform/android/widgets/player_widget_publisher.dart';
import '../../settings/domain/preferences_repository.dart';
import '../domain/audio_format_info.dart';
import '../domain/playback_state.dart';
import '../domain/playback_stats_recorder.dart';
import '../domain/playback_tracker.dart';
import '../domain/queue_order.dart';
import 'notification_controls.dart';
import '../../music_library/domain/song.dart';

/// Sesión de escucha en curso para una pista.
class _ActiveSession {
  _ActiveSession({
    required this.generation,
    required this.tracker,
    required this.startedAt,
  });

  final int generation;
  final PlaybackSessionTracker tracker;
  final DateTime startedAt;
  Future<int?>? rowId;
  int lastFlushedMs = 0;
}

/// Único servicio de reproducción de BLOOM.
///
/// Implementa `AudioHandler` de audio_service (notificación, pantalla de
/// bloqueo, controles del sistema y reproducción en segundo plano) y el
/// contrato [PlaybackController] que consume toda la interfaz.
class BloomAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler
    implements PlaybackController {
  BloomAudioHandler({
    required AudioPlayer player,
    required PreferencesRepository preferences,
    required PlaybackStatsRecorder stats,
    required PlaybackTrackLoader trackLoader,
    required ArtworkProvider artworkProvider,
    PlaybackTrackerConfig trackerConfig = const PlaybackTrackerConfig(),
    Random? random,
    int? androidSdkInt,
    PlayerWidgetPublisher? widgetPublisher,
  }) : _player = player,
       _preferences = preferences,
       _stats = stats,
       _loader = trackLoader,
       _artwork = artworkProvider,
       _trackerConfig = trackerConfig,
       _random = random ?? Random(),
       _androidSdkInt = androidSdkInt,
       _widgetPublisher = widgetPublisher ?? const NoopPlayerWidgetPublisher() {
    _bindPlayer();
  }

  final AudioPlayer _player;
  final PreferencesRepository _preferences;
  final PlaybackStatsRecorder _stats;
  final PlaybackTrackLoader _loader;
  final ArtworkProvider _artwork;
  final PlaybackTrackerConfig _trackerConfig;
  final Random _random;
  final int? _androidSdkInt;
  final PlayerWidgetPublisher _widgetPublisher;
  String? _lastWidgetSignature;
  PlayerWidgetSnapshot? _queuedWidgetSnapshot;
  bool _publishingWidget = false;

  final StreamController<PlaybackState> _stateController =
      StreamController<PlaybackState>.broadcast();

  final List<StreamSubscription<dynamic>> _subscriptions = [];
  StreamSubscription<dynamic>? _noisySubscription;
  StreamSubscription<dynamic>? _interruptionSubscription;

  PlaybackState _state = PlaybackState.idle;
  List<PlaybackTrack> _canonicalQueue = const [];
  List<PlaybackTrack> _effectiveQueue = const [];
  PlaybackRepeatMode _repeatMode = PlaybackRepeatMode.off;
  bool _shuffleEnabled = false;
  PlaybackOrigin? _origin;
  int? _playlistId;
  int _currentIndex = 0;
  bool _initialized = false;
  int _queueSerial = 0;
  int _lastNotifiedSerial = -1;
  int _loadGeneration = 0;
  bool _loadingQueue = false;
  int _lastServicePublishMs = 0;
  String _lastServiceSignature = '';
  int _lastPosMs = 0;
  String? _errorMessage;
  Uri? _currentArtUri;
  int? _currentArtSongId;

  _ActiveSession? _session;
  int _sessionGeneration = 0;

  // ---------------------------------------------------------------------------
  // PlaybackController
  // ---------------------------------------------------------------------------

  @override
  PlaybackState get state => _state;

  @override
  Stream<PlaybackState> get stateStream => _stateController.stream;

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    await _configureAudioSession();
    final prefs = await _preferences.loadPlaybackPreferences();
    _repeatMode = prefs.repeatMode;
    _shuffleEnabled = prefs.shuffleEnabled;
    await _restorePlaybackState();
    try {
      await _player.setLoopMode(_loopMode);
    } catch (_) {
      // Sin motor disponible (pruebas/escritorio) el estado sigue siendo válido.
    }
    _emitState();
  }

  @override
  Future<void> playQueue(
    List<PlaybackTrack> tracks, {
    int startIndex = 0,
    required PlaybackOrigin origin,
    int? playlistId,
  }) async {
    if (tracks.isEmpty) return;
    final start = startIndex.clamp(0, tracks.length - 1);

    await _finishSession(completed: false);
    _session = null;
    _canonicalQueue = List.unmodifiable(tracks);
    _origin = origin;
    _playlistId = playlistId;
    _errorMessage = null;
    _queueSerial++;

    final order = effectiveQueueOrder(
      tracks.length,
      startIndex: start,
      shuffle: _shuffleEnabled,
      random: _random,
    );
    final effective = [for (final index in order) tracks[index]];
    final effectiveStart = order.indexOf(start);
    final loaded = await _loadQueue(effective, effectiveStart, Duration.zero);
    if (!loaded) {
      _handlePlayerUpdate();
      return;
    }
    _handlePlayerUpdate();
    _playWithoutAwait();
  }

  @override
  Future<void> play() async {
    if (_effectiveQueue.isEmpty) return;
    if (_player.processingState == ProcessingState.completed) {
      _lastPosMs = 0;
      try {
        await _player.seek(
          Duration.zero,
          index: _player.currentIndex ?? _currentIndex,
        );
      } catch (_) {
        return;
      }
    }
    _playWithoutAwait();
  }

  @override
  Future<void> pause() async {
    await _player.pause();
    final session = _session;
    if (session != null) {
      unawaited(_flushSession(session, completed: session.tracker.isCompleted));
    }
    unawaited(_persistPlaybackState());
    _emitState();
  }

  @override
  Future<void> togglePlayPause() => _player.playing ? pause() : play();

  @override
  Future<void> next() async {
    if (_effectiveQueue.isEmpty) return;
    final current = _player.currentIndex ?? _currentIndex;
    final target = nextTrackIndex(
      current,
      _effectiveQueue.length,
      repeatAll: _repeatMode == PlaybackRepeatMode.all,
    );
    if (target == null) {
      if (_repeatMode == PlaybackRepeatMode.one) await seek(Duration.zero);
      return;
    }
    await _seekToIndex(target);
  }

  @override
  Future<void> previous() async {
    if (_effectiveQueue.isEmpty) return;
    if (_player.position > const Duration(seconds: 3)) {
      await seek(Duration.zero);
      return;
    }
    final current = _player.currentIndex ?? _currentIndex;
    final target = previousTrackIndex(
      current,
      _effectiveQueue.length,
      repeatAll: _repeatMode == PlaybackRepeatMode.all,
    );
    if (target == null) {
      await seek(Duration.zero);
      return;
    }
    await _seekToIndex(target);
  }

  @override
  Future<void> seek(Duration position) async {
    if (_effectiveQueue.isEmpty) return;
    _lastPosMs = position.inMilliseconds;
    try {
      await _player.seek(position);
    } catch (_) {
      return;
    }
    _emitState();
    unawaited(_persistPlaybackState());
  }

  @override
  Future<void> setRepeat(PlaybackRepeatMode mode) async {
    _repeatMode = mode;
    try {
      await _player.setLoopMode(_loopMode);
    } catch (_) {
      // El modo queda persistido aunque el motor no esté disponible.
    }
    await _savePreferences();
    _emitState();
  }

  @override
  Future<void> cycleRepeat() {
    final next = switch (_repeatMode) {
      PlaybackRepeatMode.off => PlaybackRepeatMode.all,
      PlaybackRepeatMode.all => PlaybackRepeatMode.one,
      PlaybackRepeatMode.one => PlaybackRepeatMode.off,
    };
    return setRepeat(next);
  }

  @override
  Future<void> setShuffle(bool enabled) async {
    if (_shuffleEnabled == enabled) return;
    _shuffleEnabled = enabled;
    if (_effectiveQueue.isNotEmpty && _canonicalQueue.isNotEmpty) {
      final currentTrack = _state.currentTrack;
      final position = _player.position;
      final wasPlaying = _player.playing;
      final canonicalIndex = currentTrack == null
          ? 0
          : _canonicalQueue.indexWhere((t) => t.songId == currentTrack.songId);
      final order = effectiveQueueOrder(
        _canonicalQueue.length,
        startIndex: canonicalIndex < 0 ? 0 : canonicalIndex,
        shuffle: enabled,
        random: _random,
      );
      final effective = [for (final index in order) _canonicalQueue[index]];
      final targetIndex = currentTrack == null
          ? 0
          : effective.indexWhere((t) => t.songId == currentTrack.songId);
      final loaded = await _loadQueue(
        effective,
        targetIndex < 0 ? 0 : targetIndex,
        position,
      );
      if (loaded) {
        if (wasPlaying) _playWithoutAwait();
        _handlePlayerUpdate();
      }
    }
    await _savePreferences();
    _emitState();
  }

  @override
  Future<void> toggleShuffle() => setShuffle(!_shuffleEnabled);

  @override
  Future<void> dispose() async {
    await _finishSession(completed: false);
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _noisySubscription?.cancel();
    await _interruptionSubscription?.cancel();
    await _player.dispose();
    await _stateController.close();
    await super.stop();
  }

  // ---------------------------------------------------------------------------
  // AudioHandler (audio_service): notificación, lock screen y controles remotos
  // ---------------------------------------------------------------------------

  @override
  Future<void> stop() async {
    await _finishSession(completed: false);
    await _player.stop();
    _lastPosMs = 0;
    _currentArtUri = null;
    _currentArtSongId = null;
    _emitState();
    unawaited(_persistPlaybackState());
  }

  @override
  Future<void> skipToNext() => next();

  @override
  Future<void> skipToPrevious() => previous();

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= _effectiveQueue.length) return;
    await _seekToIndex(index);
  }

  /// Acciones personalizadas de la notificación (aleatorio y repetición).
  /// Delegan en los mismos métodos que usa la interfaz Flutter para que
  /// notificación, reproductor y preferencias compartan un único estado.
  @override
  Future<dynamic> customAction(String name, [Map<String, dynamic>? extras]) {
    return BloomNotificationControls.dispatchAction(
      name,
      toggleShuffle: toggleShuffle,
      cycleRepeat: cycleRepeat,
      fallback: () => super.customAction(name, extras),
    );
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) {
    return setRepeat(switch (repeatMode) {
      AudioServiceRepeatMode.one => PlaybackRepeatMode.one,
      AudioServiceRepeatMode.all => PlaybackRepeatMode.all,
      _ => PlaybackRepeatMode.off,
    });
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) {
    return setShuffle(shuffleMode == AudioServiceShuffleMode.all);
  }

  // ---------------------------------------------------------------------------
  // Motor y estado
  // ---------------------------------------------------------------------------

  LoopMode get _loopMode => switch (_repeatMode) {
    PlaybackRepeatMode.off => LoopMode.off,
    PlaybackRepeatMode.all => LoopMode.all,
    PlaybackRepeatMode.one => LoopMode.one,
  };

  void _bindPlayer() {
    _subscriptions.add(
      _player.playerStateStream.listen((playerState) {
        if (playerState.processingState == ProcessingState.completed) {
          unawaited(_finishSession(completed: true));
          unawaited(_persistPlaybackState());
          // just_audio mantiene `playing` en true al completar la cola;
          // pausar deja el estado real en "terminado, en pausa".
          unawaited(_player.pause());
        } else if (!playerState.playing && _session != null) {
          final session = _session!;
          unawaited(
            _flushSession(session, completed: session.tracker.isCompleted),
          );
          unawaited(_persistPlaybackState());
        }
        _handlePlayerUpdate();
      }),
    );
    _subscriptions.add(
      _player.currentIndexStream.listen((_) => _handlePlayerUpdate()),
    );
    _subscriptions.add(
      _player.durationStream.listen((_) {
        if (!_loadingQueue) _emitState();
      }),
    );
    _subscriptions.add(
      _player.positionStream.listen((position) {
        // Mientras se recarga la cola no se contabiliza ni se emite posición.
        if (_loadingQueue) return;
        _onPosition(position);
        _emitState();
      }),
    );
    _subscriptions.add(
      _player.errorStream.listen((error) {
        _errorMessage = 'No se pudo reproducir este archivo.';
        _emitState();
      }),
    );
  }

  Future<void> _configureAudioSession() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      _noisySubscription = session.becomingNoisyEventStream.listen((_) {
        pause();
      });
      _interruptionSubscription = session.interruptionEventStream.listen((
        event,
      ) {
        if (!event.begin) return;
        if (event.type == AudioInterruptionType.pause ||
            event.type == AudioInterruptionType.unknown) {
          pause();
        }
      });
    } catch (_) {
      // audio_session no está disponible en todos los entornos de prueba.
    }
  }

  Future<bool> _loadQueue(
    List<PlaybackTrack> effective,
    int index,
    Duration initialPosition,
  ) async {
    final generation = ++_loadGeneration;
    final effectiveStart = index < 0 || index >= effective.length ? 0 : index;
    _loadingQueue = true;
    _effectiveQueue = List.unmodifiable(effective);
    _currentIndex = effectiveStart;
    _lastPosMs = initialPosition.inMilliseconds;
    try {
      await _player.setAudioSources(
        [
          for (final track in effective)
            AudioSource.uri(Uri.parse(track.contentUri)),
        ],
        initialIndex: effectiveStart,
        initialPosition: initialPosition,
        preload: true,
      );
      if (generation != _loadGeneration) return false;
      await _player.setLoopMode(_loopMode);
      _errorMessage = null;
    } catch (_) {
      if (generation != _loadGeneration) return false;
      _errorMessage = 'No se pudo reproducir este archivo.';
      _effectiveQueue = const [];
      _currentIndex = 0;
      _lastPosMs = 0;
      return false;
    } finally {
      if (generation == _loadGeneration) _loadingQueue = false;
    }
    _publishQueue();
    return true;
  }

  void _playWithoutAwait() {
    unawaited(
      _player.play().catchError((Object _) {
        _errorMessage = 'No se pudo reproducir este archivo.';
        _emitState();
      }),
    );
  }

  Future<void> _seekToIndex(int index) async {
    _lastPosMs = 0;
    try {
      await _player.seek(Duration.zero, index: index);
    } catch (_) {
      _errorMessage = 'No se pudo reproducir este archivo.';
      _emitState();
      return;
    }
    _handlePlayerUpdate();
  }

  void _handlePlayerUpdate() {
    // Mientras se recarga la cola, just_audio puede informar de un índice
    // transitorio; no debe tratarse como cambio real de pista.
    if (_loadingQueue) return;
    final playerIndex = _player.currentIndex;
    if (playerIndex != null &&
        playerIndex >= 0 &&
        playerIndex < _effectiveQueue.length) {
      _currentIndex = playerIndex;
    }
    final previousTrack = _state.currentTrack;
    _emitState();

    if (_effectiveQueue.isEmpty || playerIndex == null) return;
    if (playerIndex < 0 || playerIndex >= _effectiveQueue.length) return;
    final newTrack = _effectiveQueue[playerIndex];
    final trackChanged = previousTrack?.songId != newTrack.songId;
    final newQueueSerial = _lastNotifiedSerial != _queueSerial;
    if (trackChanged || newQueueSerial) {
      _lastNotifiedSerial = _queueSerial;
      _onTrackChanged(newTrack, completedPrevious: _wasNearEnd(previousTrack));
    }
  }

  void _onTrackChanged(PlaybackTrack track, {required bool completedPrevious}) {
    unawaited(_finishSession(completed: completedPrevious));
    _session = null;
    _lastPosMs = 0;
    _currentArtUri = null;
    _currentArtSongId = null;
    unawaited(_loadArtworkFor(track));
    unawaited(_persistPlaybackState());
    _publishServiceState(_state);
  }

  void _emitState() {
    final queue = _effectiveQueue;
    final playerIndex = _player.currentIndex;
    var index = _currentIndex;
    if (playerIndex != null && playerIndex >= 0 && playerIndex < queue.length) {
      index = playerIndex;
    }
    if (index >= queue.length) index = queue.isEmpty ? 0 : queue.length - 1;
    final track = queue.isEmpty ? null : queue[index];
    final playerDuration = _player.duration;
    final duration = playerDuration != null && playerDuration > Duration.zero
        ? playerDuration
        : (track?.duration ?? Duration.zero);
    var position = _player.position;
    if (duration > Duration.zero && position > duration) position = duration;

    final next = PlaybackState(
      currentTrack: track,
      queue: queue,
      currentIndex: index,
      playing: _player.playing,
      buffering:
          _player.processingState == ProcessingState.loading ||
          _player.processingState == ProcessingState.buffering,
      position: position,
      duration: duration,
      repeatMode: _repeatMode,
      shuffleEnabled: _shuffleEnabled,
      origin: _origin,
      playlistId: _playlistId,
      errorMessage: _errorMessage,
    );
    _state = next;
    _publishWidgetState();
    if (!_stateController.isClosed) _stateController.add(next);
    _publishServiceState(next);
  }

  /// Publica una instantánea ligera para el widget nativo solo cuando cambian
  /// los datos relevantes (nunca en cada tick de posición). Las publicaciones
  /// se serializan y se conserva solo la última pendiente para evitar carreras
  /// entre la pista y la carga asíncrona de su portada.
  void _publishWidgetState() {
    final track = _state.currentTrack;
    final hasArt = track != null && _currentArtSongId == track.songId;
    final artUri = hasArt ? _currentArtUri : null;
    final artworkPath = artUri != null && artUri.scheme == 'file'
        ? artUri.toFilePath()
        : null;
    final technical = track == null
        ? ''
        : AudioFormatInfo.describe(
                mimeType: track.mimeType,
                codec: track.codec,
                fileName: track.fileName,
                bitrateBps: track.bitrateBps,
                sampleRateHz: track.sampleRateHz,
                bitDepth: track.bitDepth,
              ) ??
              '';
    final snapshot = track == null
        ? PlayerWidgetSnapshot.empty
        : PlayerWidgetSnapshot(
            hasTrack: true,
            songId: track.songId,
            title: track.title,
            artist: track.artist,
            isPlaying: _state.playing,
            artworkPath: artworkPath,
            durationMs: _state.duration.inMilliseconds,
            technicalInfo: technical,
          );
    final signature = snapshot.signature;
    if (signature == _lastWidgetSignature ||
        signature == _queuedWidgetSnapshot?.signature) {
      return;
    }
    _queuedWidgetSnapshot = snapshot;
    if (!_publishingWidget) unawaited(_drainWidgetPublications());
  }

  Future<void> _drainWidgetPublications() async {
    _publishingWidget = true;
    try {
      while (_queuedWidgetSnapshot != null) {
        final snapshot = _queuedWidgetSnapshot!;
        _queuedWidgetSnapshot = null;
        if (snapshot.signature == _lastWidgetSignature) continue;
        try {
          await _widgetPublisher.publish(snapshot);
        } catch (_) {
          // Un fallo del Home Widget nunca debe interrumpir la reproducción.
        }
        _lastWidgetSignature = snapshot.signature;
      }
    } finally {
      _publishingWidget = false;
    }
  }

  void _publishQueue() {
    queue.add([
      for (final track in _effectiveQueue)
        MediaItem(
          id: '${track.songId}',
          title: track.title,
          artist: track.artist,
          album: track.album,
          duration: track.duration,
        ),
    ]);
  }

  void _publishServiceState(PlaybackState state) {
    final track = state.currentTrack;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final signature =
        '${track?.songId}|${state.playing}|${state.buffering}|'
        '${_player.processingState}|${state.currentIndex}|${state.queue.length}|'
        '${state.repeatMode}|${state.shuffleEnabled}|${state.duration.inMilliseconds}|'
        '${_currentArtSongId == track?.songId ? _currentArtUri : null}|'
        '${state.errorMessage}';
    // La notificación del sistema no necesita 5 actualizaciones por segundo:
    // se publica de inmediato cualquier cambio de estado y la posición se
    // limita a ~2 Hz para respetar el rate limit de notificaciones de Android.
    if (signature == _lastServiceSignature &&
        nowMs - _lastServicePublishMs < 500) {
      return;
    }
    _lastServiceSignature = signature;
    _lastServicePublishMs = nowMs;
    final processingState = switch (_player.processingState) {
      ProcessingState.idle => AudioProcessingState.idle,
      ProcessingState.loading => AudioProcessingState.loading,
      ProcessingState.buffering => AudioProcessingState.buffering,
      ProcessingState.ready => AudioProcessingState.ready,
      ProcessingState.completed => AudioProcessingState.completed,
    };
    playbackState.add(
      audio_service.PlaybackState(
        controls: BloomNotificationControls.build(
          playing: state.playing,
          shuffleEnabled: state.shuffleEnabled,
          repeatMode: state.repeatMode,
        ),
        systemActions: const {MediaAction.seek},
        androidCompactActionIndices:
            BloomNotificationControls.compactIndicesForSdk(_androidSdkInt),
        processingState: processingState,
        playing: state.playing,
        updatePosition: state.position,
        bufferedPosition: state.position,
        speed: 1.0,
        queueIndex: state.queue.isEmpty ? null : state.currentIndex,
        repeatMode: switch (state.repeatMode) {
          PlaybackRepeatMode.off => AudioServiceRepeatMode.none,
          PlaybackRepeatMode.all => AudioServiceRepeatMode.all,
          PlaybackRepeatMode.one => AudioServiceRepeatMode.one,
        },
        shuffleMode: state.shuffleEnabled
            ? AudioServiceShuffleMode.all
            : AudioServiceShuffleMode.none,
      ),
    );
    if (track != null) {
      final hasArt = _currentArtSongId == track.songId;
      mediaItem.add(
        MediaItem(
          id: '${track.songId}',
          title: track.title,
          artist: track.artist,
          album: track.album,
          duration: state.duration > Duration.zero
              ? state.duration
              : track.duration,
          artUri: hasArt ? _currentArtUri : null,
        ),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Estadísticas y persistencia
  // ---------------------------------------------------------------------------

  void _onPosition(Duration position) {
    final track = _state.currentTrack;
    if (track == null) return;
    final posMs = position.inMilliseconds;

    // Si el motor ya avanzó a otra pista, no sumamos el salto como escucha.
    final playerIndex = _player.currentIndex;
    if (playerIndex != null &&
        playerIndex >= 0 &&
        playerIndex < _effectiveQueue.length &&
        _effectiveQueue[playerIndex].songId != track.songId) {
      _lastPosMs = posMs;
      _handlePlayerUpdate();
      return;
    }

    final previousMs = _lastPosMs;
    final isPlaying =
        _player.playing && _player.processingState != ProcessingState.completed;
    if (isPlaying) {
      final delta = posMs - previousMs;
      final durationMs = _currentDurationMs(track);
      if (delta > 0 && delta <= 2000) {
        _onListened(delta);
      } else if (delta < -1000 &&
          durationMs > 0 &&
          previousMs >= durationMs - 2500) {
        // Repetición de pista (LoopMode.one): nueva sesión de escucha.
        unawaited(_finishSession(completed: true));
        _session = null;
        _lastPosMs = posMs;
        return;
      }
    }
    _lastPosMs = posMs;
  }

  int _currentDurationMs(PlaybackTrack track) {
    final playerDuration = _player.duration;
    if (playerDuration != null && playerDuration.inMilliseconds > 0) {
      return playerDuration.inMilliseconds;
    }
    return track.durationMs ?? 0;
  }

  bool _wasNearEnd(PlaybackTrack? track) {
    if (track == null) return false;
    final durationMs = _currentDurationMs(track);
    if (durationMs <= 0) return false;
    return _lastPosMs >= durationMs * AppConstants.completedFraction;
  }

  void _onListened(int deltaMs) {
    final track = _state.currentTrack;
    if (track == null) return;
    var session = _session;
    if (session == null || session.tracker.songId != track.songId) {
      session = _startSession(track);
    }
    final becameValid = session.tracker.addListened(deltaMs);
    if (becameValid) {
      unawaited(_recordValidPlay(session));
    }
    if (session.tracker.listenedMs - session.lastFlushedMs >= 5000) {
      session.lastFlushedMs = session.tracker.listenedMs;
      unawaited(_flushSession(session, completed: session.tracker.isCompleted));
      unawaited(_persistPlaybackState());
    }
  }

  _ActiveSession _startSession(PlaybackTrack track) {
    final generation = ++_sessionGeneration;
    final session = _ActiveSession(
      generation: generation,
      tracker: PlaybackSessionTracker(config: _trackerConfig)
        ..startSession(
          songId: track.songId,
          durationMs: _currentDurationMs(track),
        ),
      startedAt: DateTime.now(),
    );
    _session = session;
    session.rowId = _createSessionRow(session, track);
    return session;
  }

  Future<int?> _createSessionRow(
    _ActiveSession session,
    PlaybackTrack track,
  ) async {
    try {
      return await _stats.startSession(
        songId: track.songId,
        playlistId: _playlistId,
        startedAt: session.startedAt,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _flushSession(
    _ActiveSession session, {
    required bool completed,
  }) async {
    final rowId = await session.rowId;
    if (rowId == null) return;
    try {
      await _stats.updateSession(
        sessionId: rowId,
        listenedMs: session.tracker.listenedMs,
        completed: completed || session.tracker.isCompleted,
      );
    } catch (_) {
      // Un fallo de persistencia no debe interrumpir la reproducción.
    }
  }

  Future<void> _recordValidPlay(_ActiveSession session) async {
    final songId = session.tracker.songId;
    if (songId == null) return;
    final rowId = await session.rowId;
    if (rowId == null) return;
    try {
      await _stats.recordValidPlay(
        sessionId: rowId,
        songId: songId,
        listenedMs: session.tracker.listenedMs,
        completed: session.tracker.isCompleted,
        playedAt: DateTime.now(),
      );
    } catch (_) {
      // Ignorado: la reproducción continúa.
    }
  }

  /// Finaliza la sesión actual una sola vez (idempotente).
  Future<void> _finishSession({required bool completed}) async {
    final session = _session;
    if (session == null) return;
    _session = null;
    await _flushSession(session, completed: completed);
  }

  Future<void> _loadArtworkFor(PlaybackTrack track) async {
    String? path;
    try {
      path = await _artwork.artworkPath(
        contentUri: track.contentUri,
        cacheKey: artworkCacheKey(track.songId, track.modifiedAt),
      );
    } catch (_) {
      path = null;
    }
    if (_state.currentTrack?.songId != track.songId) return;
    _currentArtSongId = track.songId;
    _currentArtUri = path == null ? null : Uri.file(path);
    _publishWidgetState();
    _publishServiceState(_state);
  }

  Future<void> _savePreferences() {
    return _preferences.savePlaybackPreferences(
      PlaybackPreferences(
        repeatMode: _repeatMode,
        shuffleEnabled: _shuffleEnabled,
      ),
    );
  }

  Future<void> _persistPlaybackState() async {
    final current = _state.currentTrack;
    if (current == null) return;
    final payload = jsonEncode({
      'canonicalIds': [for (final track in _canonicalQueue) track.songId],
      'effectiveIds': [for (final track in _effectiveQueue) track.songId],
      'currentTrackId': current.songId,
      'positionMs': _state.position.inMilliseconds,
      'origin': _origin?.name,
      'playlistId': _playlistId,
    });
    try {
      await _preferences.setValue(AppConstants.prefLastPlayback, payload);
    } catch (_) {
      // Persistencia best-effort.
    }
  }

  Future<void> _restorePlaybackState() async {
    final raw = await _preferences.getValue(AppConstants.prefLastPlayback);
    if (raw == null || raw.isEmpty) return;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      List<int> readIds(String key) => (data[key] as List<dynamic>? ?? const [])
          .whereType<num>()
          .map((value) => value.toInt())
          .toList();
      final canonicalIds = readIds('canonicalIds');
      final effectiveIds = readIds('effectiveIds');
      final currentId = (data['currentTrackId'] as num?)?.toInt();
      final positionMs = (data['positionMs'] as num?)?.toInt() ?? 0;
      if (canonicalIds.isEmpty || currentId == null) return;

      final loaded = await _loader.loadAvailableTracks(canonicalIds);
      final byId = {for (final track in loaded) track.songId: track};
      if (!byId.containsKey(currentId)) return;

      final canonical = [
        for (final id in canonicalIds)
          if (byId[id] != null) byId[id]!,
      ];
      var effective = [
        for (final id in effectiveIds)
          if (byId[id] != null) byId[id]!,
      ];
      if (effective.isEmpty) effective = canonical;
      final index = effective.indexWhere((track) => track.songId == currentId);
      if (index < 0) return;

      final originName = data['origin'] as String?;
      _origin = PlaybackOrigin.values
          .where((o) => o.name == originName)
          .firstOrNull;
      _playlistId = (data['playlistId'] as num?)?.toInt();
      _canonicalQueue = List.unmodifiable(canonical);
      _queueSerial++;

      final loadedOk = await _loadQueue(
        effective,
        index,
        Duration(milliseconds: positionMs < 0 ? 0 : positionMs),
      );
      if (!loadedOk) {
        _effectiveQueue = const [];
        _canonicalQueue = const [];
        return;
      }
      _handlePlayerUpdate();
    } catch (_) {
      // Estado persistido inválido o pista inaccesible: se ignora.
      _effectiveQueue = const [];
      _canonicalQueue = const [];
    }
  }
}
