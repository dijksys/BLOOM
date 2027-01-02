import 'dart:convert';

import 'package:home_widget/home_widget.dart';

/// Instantánea ligera del reproductor para el Home Widget nativo de Android.
///
/// No contiene la cola, la posición ni el estado de reproducción: el widget
/// 2×1 solo muestra identidad y portada; el estado se consulta en la
/// MediaSession real desde el reproductor flotante.
class PlayerWidgetSnapshot {
  const PlayerWidgetSnapshot({
    required this.hasTrack,
    this.songId,
    this.title = '',
    this.artist = '',
    this.artworkPath,
    this.durationMs = 0,
    this.technicalInfo = '',
  });

  static const empty = PlayerWidgetSnapshot(hasTrack: false);

  final bool hasTrack;
  final int? songId;
  final String title;
  final String artist;
  final String? artworkPath;
  final int durationMs;
  final String technicalInfo;

  /// Firma de los datos que el widget muestra. Excluye la posición para no
  /// actualizar el AppWidget en cada tick del reproductor.
  String get signature =>
      jsonEncode([hasTrack, songId, title, artist, artworkPath, technicalInfo]);
}

/// Contrato inyectable para que el handler no dependa de Android/HomeWidget.
abstract interface class PlayerWidgetPublisher {
  Future<void> publish(PlayerWidgetSnapshot snapshot);
}

/// Implementación para pruebas o entornos sin widget nativo.
class NoopPlayerWidgetPublisher implements PlayerWidgetPublisher {
  const NoopPlayerWidgetPublisher();

  @override
  Future<void> publish(PlayerWidgetSnapshot snapshot) async {}
}

typedef WidgetDataSaver = Future<bool?> Function(String key, Object? value);
typedef WidgetUpdateTrigger = Future<bool?> Function();

/// Publica la instantánea en las preferencias compartidas de HomeWidget y
/// pide al proveedor nativo que reconstruya sus RemoteViews.
class HomeWidgetPlayerWidgetPublisher implements PlayerWidgetPublisher {
  HomeWidgetPlayerWidgetPublisher({
    WidgetDataSaver? saveData,
    WidgetUpdateTrigger? updateWidget,
    this.widgetProvider = 'com.bloom.bloom.BloomPlayerWidgetProvider',
  }) : _saveData = saveData,
       _updateWidget = updateWidget;

  final WidgetDataSaver? _saveData;
  final WidgetUpdateTrigger? _updateWidget;
  final String widgetProvider;

  String? _lastSignature;

  @override
  Future<void> publish(PlayerWidgetSnapshot snapshot) async {
    final signature = snapshot.signature;
    if (signature == _lastSignature) return;
    final save =
        _saveData ??
        (key, value) => HomeWidget.saveWidgetData<Object?>(key, value);
    final data = <String, Object>{
      'bloom_has_track': snapshot.hasTrack,
      'bloom_track_id': snapshot.songId ?? 0,
      'bloom_track_title': snapshot.title,
      'bloom_track_artist': snapshot.artist,
      'bloom_artwork_path': snapshot.artworkPath ?? '',
      'bloom_duration_ms': snapshot.durationMs,
      'bloom_technical_info': snapshot.technicalInfo,
    };
    for (final entry in data.entries) {
      await save(entry.key, entry.value);
    }
    final update =
        _updateWidget ??
        () => HomeWidget.updateWidget(qualifiedAndroidName: widgetProvider);
    await update();
    _lastSignature = signature;
  }
}
