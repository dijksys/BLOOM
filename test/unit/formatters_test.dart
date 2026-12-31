import 'package:bloom/core/utils/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formatDuration formatea minutos y segundos', () {
    expect(formatDuration(Duration.zero), '0:00');
    expect(formatDuration(const Duration(seconds: 5)), '0:05');
    expect(formatDuration(const Duration(seconds: 65)), '1:05');
    expect(formatDuration(const Duration(minutes: 59, seconds: 59)), '59:59');
  });

  test('formatDuration incluye horas cuando corresponde', () {
    expect(
      formatDuration(const Duration(hours: 1, minutes: 2, seconds: 3)),
      '1:02:03',
    );
  });

  test('formatDuration trata duraciones negativas como cero', () {
    expect(formatDuration(const Duration(seconds: -4)), '0:00');
  });

  test('playbackProgress calcula la fracción y se limita a [0, 1]', () {
    expect(
      playbackProgress(
        const Duration(seconds: 30),
        const Duration(seconds: 120),
      ),
      0.25,
    );
    expect(playbackProgress(Duration.zero, const Duration(seconds: 120)), 0);
    expect(
      playbackProgress(
        const Duration(seconds: 150),
        const Duration(seconds: 120),
      ),
      1,
    );
    expect(playbackProgress(const Duration(seconds: 10), Duration.zero), 0);
    expect(
      playbackProgress(
        const Duration(seconds: -10),
        const Duration(seconds: 120),
      ),
      0,
    );
  });

  test('formatDateTime usa formato dd/mm/aaaa hh:mm', () {
    final date = DateTime(2026, 3, 5, 9, 7);
    expect(formatDateTime(date), '05/03/2026 09:07');
  });
}
