import 'package:bloom/features/player/domain/playback_tracker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PlaybackTrackerConfig', () {
    const config = PlaybackTrackerConfig();

    test('canción normal: umbral de 30 segundos', () {
      expect(
        config.thresholdFor(const Duration(minutes: 3)),
        const Duration(seconds: 30),
      );
    });

    test('duración desconocida: umbral de 30 segundos', () {
      expect(config.thresholdFor(null), const Duration(seconds: 30));
      expect(config.thresholdFor(Duration.zero), const Duration(seconds: 30));
    });

    test('canción corta: 50 % de su duración', () {
      expect(
        config.thresholdFor(const Duration(seconds: 40)),
        const Duration(seconds: 20),
      );
      expect(
        config.thresholdFor(const Duration(seconds: 20)),
        const Duration(seconds: 10),
      );
    });

    test('canción de 60 segundos o más: umbral de 30 segundos', () {
      expect(
        config.thresholdFor(const Duration(seconds: 60)),
        const Duration(seconds: 30),
      );
      expect(
        config.thresholdFor(const Duration(seconds: 61)),
        const Duration(seconds: 30),
      );
    });

    test('umbral configurable', () {
      const custom = PlaybackTrackerConfig(minListened: Duration(seconds: 10));
      expect(
        custom.thresholdFor(const Duration(minutes: 3)),
        const Duration(seconds: 10),
      );
    });
  });

  group('PlaybackSessionTracker', () {
    test('cuenta una sola vez al alcanzar 30 s escuchados', () {
      final tracker = PlaybackSessionTracker();
      tracker.startSession(songId: 7, durationMs: 200000);

      expect(tracker.addListened(15000), isFalse);
      expect(tracker.isCounted, isFalse);
      expect(tracker.addListened(10000), isFalse);
      // 25 s: aún no.
      expect(tracker.isCounted, isFalse);
      expect(tracker.addListened(5000), isTrue);
      expect(tracker.isCounted, isTrue);
      expect(tracker.listenedMs, 30000);
      // Pausar/reanudar y seguir escuchando no vuelve a contar.
      expect(tracker.addListened(30000), isFalse);
      expect(tracker.addListened(30000), isFalse);
      expect(tracker.listenedMs, 90000);
    });

    test('no cuenta con menos del umbral', () {
      final tracker = PlaybackSessionTracker();
      tracker.startSession(songId: 1, durationMs: 180000);
      tracker.addListened(29999);
      expect(tracker.isCounted, isFalse);
      expect(tracker.addListened(1), isTrue);
    });

    test('canción corta se cuenta al 50 %', () {
      final tracker = PlaybackSessionTracker();
      tracker.startSession(songId: 2, durationMs: 30000);
      expect(tracker.threshold, const Duration(seconds: 15));
      expect(tracker.addListened(14999), isFalse);
      expect(tracker.addListened(1), isTrue);
      expect(tracker.isCompleted, isFalse);
    });

    test('ignora deltas nulos o negativos (saltos hacia atrás)', () {
      final tracker = PlaybackSessionTracker();
      tracker.startSession(songId: 3, durationMs: 180000);
      expect(tracker.addListened(0), isFalse);
      expect(tracker.addListened(-500), isFalse);
      expect(tracker.listenedMs, 0);
      expect(tracker.isCounted, isFalse);
    });

    test('una sesión nueva reinicia el contador', () {
      final tracker = PlaybackSessionTracker();
      tracker.startSession(songId: 4, durationMs: 180000);
      tracker.addListened(30000);
      expect(tracker.isCounted, isTrue);

      tracker.startSession(songId: 5, durationMs: 180000);
      expect(tracker.songId, 5);
      expect(tracker.listenedMs, 0);
      expect(tracker.isCounted, isFalse);
      expect(tracker.addListened(1000), isFalse);
    });

    test('marca completada al 95 % de la duración', () {
      final tracker = PlaybackSessionTracker();
      tracker.startSession(songId: 6, durationMs: 40000);
      tracker.addListened(37000);
      expect(tracker.isCompleted, isFalse);
      tracker.addListened(1000);
      expect(tracker.isCompleted, isTrue);
    });

    test('sin sesión activa no acumula', () {
      final tracker = PlaybackSessionTracker();
      expect(tracker.addListened(30000), isFalse);
      expect(tracker.listenedMs, 0);
    });
  });
}
