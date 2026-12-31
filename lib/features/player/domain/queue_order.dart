import 'dart:math';

/// Devuelve el orden efectivo de una cola.
///
/// Con aleatorio activo, la pista actual queda primera y el resto se baraja.
List<int> effectiveQueueOrder(
  int length, {
  required int startIndex,
  required bool shuffle,
  Random? random,
}) {
  final order = List<int>.generate(length, (i) => i);
  if (!shuffle || length <= 1) return order;
  final rest = order.where((i) => i != startIndex).toList()..shuffle(random);
  return [startIndex, ...rest];
}

/// Índice de la siguiente pista según el modo de repetición.
int? nextTrackIndex(int current, int length, {required bool repeatAll}) {
  if (length == 0) return null;
  if (current + 1 < length) return current + 1;
  return repeatAll ? 0 : null;
}

/// Índice de la pista anterior; `null` si no hay anterior.
int? previousTrackIndex(int current, int length, {required bool repeatAll}) {
  if (length == 0) return null;
  if (current > 0) return current - 1;
  return repeatAll ? length - 1 : null;
}
