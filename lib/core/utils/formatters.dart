/// Formatea una duración como `m:ss` o `h:mm:ss`.
String formatDuration(Duration duration) {
  final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  final ss = seconds.toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:$ss';
  }
  return '$minutes:$ss';
}

/// Formatea una fecha local como `dd/mm/aaaa hh:mm`.
String formatDateTime(DateTime dateTime) {
  final local = dateTime.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(local.day)}/${two(local.month)}/${local.year} '
      '${two(local.hour)}:${two(local.minute)}';
}

/// Fracción de progreso entre 0 y 1, segura ante duraciones nulas o cero.
double playbackProgress(Duration position, Duration duration) {
  if (duration.inMilliseconds <= 0) return 0;
  final value = position.inMilliseconds / duration.inMilliseconds;
  return value.clamp(0.0, 1.0);
}
