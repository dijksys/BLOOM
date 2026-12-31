import 'package:audio_service/audio_service.dart';

import '../domain/playback_state.dart';

/// Construye los controles de la notificación multimedia de BLOOM y resuelve
/// las acciones personalizadas contra el mismo `BloomAudioHandler`.
///
/// Orden de los controles:
/// 0 Anterior · 1 Aleatorio · 2 Reproducir/Pausar · 3 Repetición · 4 Siguiente
abstract final class BloomNotificationControls {
  static const String shuffleActionName = 'bloom.toggleShuffle';
  static const String repeatActionName = 'bloom.cycleRepeat';

  static const String shuffleOffIcon = 'drawable/ic_bloom_shuffle';
  static const String shuffleOnIcon = 'drawable/ic_bloom_shuffle_on';
  static const String repeatOffIcon = 'drawable/ic_bloom_repeat';
  static const String repeatAllIcon = 'drawable/ic_bloom_repeat_on';
  static const String repeatOneIcon = 'drawable/ic_bloom_repeat_one';

  /// Vista compacta (Android 13+): anterior, reproducir/pausar y siguiente.
  static const List<int> compactActionIndices = [0, 2, 4];

  /// Fallback para Android < 13: audio_service solo añade a la notificación
  /// los controles nativos (anterior, reproducir/pausar, siguiente), por lo
  /// que los índices 0, 2 y 4 desbordarían la lista de acciones nativas.
  static const List<int> legacyCompactActionIndices = [0, 1, 2];

  static List<int> compactIndicesForSdk(int? androidSdkInt) {
    if (androidSdkInt != null && androidSdkInt < 33) {
      return legacyCompactActionIndices;
    }
    return compactActionIndices;
  }

  static List<MediaControl> build({
    required bool playing,
    required bool shuffleEnabled,
    required PlaybackRepeatMode repeatMode,
  }) {
    return [
      MediaControl.skipToPrevious,
      shuffleControl(shuffleEnabled),
      playing ? MediaControl.pause : MediaControl.play,
      repeatControl(repeatMode),
      MediaControl.skipToNext,
    ];
  }

  static MediaControl shuffleControl(bool enabled) {
    return MediaControl.custom(
      androidIcon: enabled ? shuffleOnIcon : shuffleOffIcon,
      label: enabled ? 'Aleatorio activado' : 'Aleatorio desactivado',
      name: shuffleActionName,
    );
  }

  static MediaControl repeatControl(PlaybackRepeatMode mode) {
    return switch (mode) {
      PlaybackRepeatMode.off => MediaControl.custom(
        androidIcon: repeatOffIcon,
        label: 'Repetición desactivada',
        name: repeatActionName,
      ),
      PlaybackRepeatMode.all => MediaControl.custom(
        androidIcon: repeatAllIcon,
        label: 'Repetir toda la cola',
        name: repeatActionName,
      ),
      PlaybackRepeatMode.one => MediaControl.custom(
        androidIcon: repeatOneIcon,
        label: 'Repetir una canción',
        name: repeatActionName,
      ),
    };
  }

  /// Enruta una acción personalizada de la notificación. Las acciones
  /// desconocidas se delegan en [fallback] (comportamiento de la clase base).
  static Future<dynamic> dispatchAction(
    String name, {
    required Future<void> Function() toggleShuffle,
    required Future<void> Function() cycleRepeat,
    required Future<dynamic> Function() fallback,
  }) {
    return switch (name) {
      shuffleActionName => toggleShuffle(),
      repeatActionName => cycleRepeat(),
      _ => fallback(),
    };
  }
}
