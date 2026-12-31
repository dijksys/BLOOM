import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_providers.dart';
import '../../../platform/android/audio_library/device_audio_library.dart';

/// Estado de permisos y exploración de la biblioteca.
class LibraryState {
  const LibraryState({
    this.permission,
    this.scanning = false,
    this.errorMessage,
    this.initialized = false,
  });

  /// `null` mientras aún no se ha comprobado el permiso.
  final AudioPermissionStatus? permission;
  final bool scanning;
  final String? errorMessage;
  final bool initialized;

  bool get hasPermission => permission == AudioPermissionStatus.granted;

  bool get permanentlyDenied =>
      permission == AudioPermissionStatus.permanentlyDenied;

  LibraryState copyWith({
    AudioPermissionStatus? permission,
    bool? scanning,
    String? errorMessage,
    bool clearError = false,
    bool? initialized,
  }) {
    return LibraryState(
      permission: permission ?? this.permission,
      scanning: scanning ?? this.scanning,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      initialized: initialized ?? this.initialized,
    );
  }
}

/// Coordina permisos de audio y escaneo incremental de MediaStore.
class LibraryController extends Notifier<LibraryState> {
  Future<void>? _initializing;

  @override
  LibraryState build() => const LibraryState();

  /// Comprueba el permiso al arrancar y lo solicita si aún no está concedido.
  Future<void> initialize() {
    if (state.initialized) return Future.value();
    return _initializing ??= _initialize().whenComplete(
      () => _initializing = null,
    );
  }

  Future<void> _initialize() async {
    final device = ref.read(deviceAudioLibraryProvider);
    try {
      var status = await device.checkPermission();
      if (status != AudioPermissionStatus.granted) {
        status = await device.requestPermission();
      }
      state = state.copyWith(
        permission: status,
        initialized: true,
        clearError: true,
      );
      if (status == AudioPermissionStatus.granted) await _scan();
    } catch (_) {
      state = state.copyWith(
        permission: AudioPermissionStatus.denied,
        initialized: true,
        errorMessage: 'No se pudo comprobar el permiso de audio.',
      );
    }
  }

  /// Acción de "Conceder permiso" / "Explorar biblioteca".
  Future<void> explore() async {
    if (state.scanning) return;
    final device = ref.read(deviceAudioLibraryProvider);
    try {
      var status = await device.checkPermission();
      if (status != AudioPermissionStatus.granted) {
        if (state.permanentlyDenied) {
          await device.openAppSettings();
          status = await device.checkPermission();
          if (status != AudioPermissionStatus.granted) {
            state = state.copyWith(permission: status, initialized: true);
            return;
          }
        } else {
          status = await device.requestPermission();
        }
      }
      state = state.copyWith(
        permission: status,
        initialized: true,
        clearError: true,
      );
      if (status == AudioPermissionStatus.granted) await _scan();
    } catch (_) {
      state = state.copyWith(
        errorMessage: 'No se pudo acceder a la biblioteca del dispositivo.',
      );
    }
  }

  Future<void> rescan() => explore();

  Future<void> _scan() async {
    state = state.copyWith(scanning: true, clearError: true);
    try {
      await ref.read(audioLibraryScannerProvider).scan();
      state = state.copyWith(scanning: false);
    } catch (_) {
      state = state.copyWith(
        scanning: false,
        errorMessage: 'No se pudo explorar la biblioteca. Inténtalo de nuevo.',
      );
    }
  }
}

final libraryControllerProvider =
    NotifierProvider<LibraryController, LibraryState>(LibraryController.new);
