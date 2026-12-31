import 'dart:math';

import 'package:bloom/features/player/domain/queue_order.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sin aleatorio conserva el orden original', () {
    expect(effectiveQueueOrder(4, startIndex: 2, shuffle: false), [0, 1, 2, 3]);
  });

  test(
    'con aleatorio la pista actual queda primera y el resto es permutación',
    () {
      final order = effectiveQueueOrder(
        6,
        startIndex: 3,
        shuffle: true,
        random: Random(42),
      );
      expect(order.first, 3);
      expect(order, hasLength(6));
      expect(order.toSet(), {0, 1, 2, 3, 4, 5});
    },
  );

  test('cola vacía o de una pista', () {
    expect(effectiveQueueOrder(0, startIndex: 0, shuffle: true), isEmpty);
    expect(effectiveQueueOrder(1, startIndex: 0, shuffle: true), [0]);
  });

  test('siguiente pista sin repetición no desborda', () {
    expect(nextTrackIndex(0, 3, repeatAll: false), 1);
    expect(nextTrackIndex(2, 3, repeatAll: false), isNull);
    expect(nextTrackIndex(0, 0, repeatAll: false), isNull);
  });

  test('siguiente pista con repetición de cola vuelve al inicio', () {
    expect(nextTrackIndex(2, 3, repeatAll: true), 0);
    expect(nextTrackIndex(0, 3, repeatAll: true), 1);
  });

  test('anterior con y sin repetición de cola', () {
    expect(previousTrackIndex(2, 3, repeatAll: false), 1);
    expect(previousTrackIndex(0, 3, repeatAll: false), isNull);
    expect(previousTrackIndex(0, 3, repeatAll: true), 2);
    expect(previousTrackIndex(0, 0, repeatAll: true), isNull);
  });
}
