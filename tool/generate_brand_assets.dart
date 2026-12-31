// Genera todos los recursos derivados del logo ORIGINAL de BLOOM.
//
// Fuente de verdad: BLOOM.png (raíz del repositorio, 1080x1080 RGBA, marca
// blanca con fondo transparente). El archivo original nunca se escribe.
//
// Uso: dart run tool/generate_brand_assets.dart
import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart' as img;

import 'verify_brand_assets.dart';

const String _originalPath = 'BLOOM.png';
const String _brandDir = 'assets/brand';
const String _imagesDir = 'assets/images';
const String _resDir = 'android/app/src/main/res';

// Colores de marca.
const int _inkDark = 0x111111;
const int _inkWhite = 0xFFFFFF;
const int _inkPlaceholder = 0xD4D4D4;
const int _bgWhite = 0xFFFFFF;
const int _bgPlaceholder = 0xF5F5F5;

// Tamaños y proporciones (la marca se escala dentro del lienzo conservando
// su relación de aspecto original).
const int _standaloneSize = 1024;
const int _iconSize = 1024;
const int _placeholderSize = 600;
const int _notificationAssetSize = 512;

const double _standaloneFraction = 0.86;
const double _foregroundFraction = 0.56;
const double _iconFraction = 0.58;
const double _placeholderFraction = 0.50;
const double _notificationFraction = 0.84;

/// Mapa de densidades para el icono monocromático de notificación (24 dp).
const Map<String, int> _notificationDensities = {
  'drawable': 96,
  'drawable-mdpi': 24,
  'drawable-hdpi': 36,
  'drawable-xhdpi': 48,
  'drawable-xxhdpi': 72,
  'drawable-xxxhdpi': 96,
};

({int x, int y, int width, int height}) _opaqueBounds(img.Image image) {
  var minX = image.width, minY = image.height, maxX = -1, maxY = -1;
  for (final pixel in image) {
    if (pixel.a > 8) {
      if (pixel.x < minX) minX = pixel.x;
      if (pixel.x > maxX) maxX = pixel.x;
      if (pixel.y < minY) minY = pixel.y;
      if (pixel.y > maxY) maxY = pixel.y;
    }
  }
  if (maxX < minX || maxY < minY) {
    throw StateError('El logo original no tiene píxeles visibles.');
  }
  return (x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1);
}

/// Recorta la marca a su caja visible y devuelve una máscara RGBA donde el
/// canal alfa es el del logo original (bordes suavizados incluidos) y el RGB
/// es blanco para que el reescalado no contamine el alfa.
img.Image _extractAlphaMask(img.Image original) {
  final bounds = _opaqueBounds(original);
  final mask = img.Image(
    width: bounds.width,
    height: bounds.height,
    numChannels: 4,
  );
  for (var y = 0; y < bounds.height; y++) {
    for (var x = 0; x < bounds.width; x++) {
      final source = original.getPixel(bounds.x + x, bounds.y + y);
      mask.setPixelRgba(x, y, 255, 255, 255, source.a.toInt());
    }
  }
  return mask;
}

/// Compone la marca sobre un lienzo cuadrado.
///
/// La opacidad del fondo ([backgroundOpacity]) y la de la marca
/// ([markOpacity]) son independientes: un fondo transparente nunca anula la
/// visibilidad de la marca. El color de la marca ([inkRgb]) se aplica
/// conservando el canal alfa original reescalado.
img.Image _compose(
  img.Image alphaMask, {
  required int size,
  required int backgroundRgb,
  required double backgroundOpacity,
  required int inkRgb,
  required double markOpacity,
  required double fraction,
}) {
  if (size <= 0) {
    throw ArgumentError.value(size, 'size', 'Debe ser positivo');
  }
  if (fraction <= 0 || fraction > 1) {
    throw ArgumentError.value(fraction, 'fraction', 'Debe estar en (0, 1]');
  }

  final maxSide = math.max(alphaMask.width, alphaMask.height);
  final target = (size * fraction).round();
  final scale = target / maxSide;
  final newW = math.max(1, (alphaMask.width * scale).round());
  final newH = math.max(1, (alphaMask.height * scale).round());
  final resized = img.copyResize(
    alphaMask,
    width: newW,
    height: newH,
    interpolation: img.Interpolation.cubic,
  );

  final bgR = (backgroundRgb >> 16) & 0xFF;
  final bgG = (backgroundRgb >> 8) & 0xFF;
  final bgB = backgroundRgb & 0xFF;
  final bgA = (backgroundOpacity.clamp(0.0, 1.0) * 255).round();

  final canvas = img.Image(width: size, height: size, numChannels: 4);
  img.fill(canvas, color: img.ColorRgba8(bgR, bgG, bgB, bgA));

  final offsetX = (size - newW) ~/ 2;
  final offsetY = (size - newH) ~/ 2;

  final inkR = (inkRgb >> 16) & 0xFF;
  final inkG = (inkRgb >> 8) & 0xFF;
  final inkB = inkRgb & 0xFF;
  final inkA = markOpacity.clamp(0.0, 1.0);

  for (final pixel in resized) {
    final sourceAlpha = (pixel.a.toInt() / 255.0) * inkA;
    if (sourceAlpha <= 0) continue;

    final x = offsetX + pixel.x;
    final y = offsetY + pixel.y;
    final destination = canvas.getPixel(x, y);
    final destAlpha = destination.a.toDouble() / 255.0;

    // Composición "source-over": la marca se pinta encima del fondo.
    final outAlpha = sourceAlpha + destAlpha * (1 - sourceAlpha);
    if (outAlpha <= 0) continue;
    final r =
        (inkR * sourceAlpha + destination.r * destAlpha * (1 - sourceAlpha)) /
        outAlpha;
    final g =
        (inkG * sourceAlpha + destination.g * destAlpha * (1 - sourceAlpha)) /
        outAlpha;
    final b =
        (inkB * sourceAlpha + destination.b * destAlpha * (1 - sourceAlpha)) /
        outAlpha;

    canvas.setPixelRgba(
      x,
      y,
      r.round().clamp(0, 255),
      g.round().clamp(0, 255),
      b.round().clamp(0, 255),
      (outAlpha * 255).round().clamp(0, 255),
    );
  }
  return canvas;
}

void _savePng(img.Image image, String path) {
  final file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(img.encodePng(image));
}

void _copyExact(String from, String to) {
  final destination = File(to);
  destination.parent.createSync(recursive: true);
  destination.writeAsBytesSync(File(from).readAsBytesSync());
}

String _sha256Of(String path) => sha256FileSync(path);

void main() {
  final originalFile = File(_originalPath);
  if (!originalFile.existsSync()) {
    fail('No se encontró el logo original en $_originalPath');
  }
  final originalHash = _sha256Of(_originalPath);
  if (originalHash != brandOriginalSha256) {
    fail(
      'El logo original $_originalPath no coincide con el SHA-256 esperado.\n'
      '  esperado: $brandOriginalSha256\n'
      '  actual:   $originalHash\n'
      'Si el logo se ha sustituido intencionadamente, actualiza '
      'brandOriginalSha256 en tool/verify_brand_assets.dart.',
    );
  }

  final originalBytes = originalFile.readAsBytesSync();
  final original = img.decodePng(originalBytes);
  if (original == null) {
    fail('$_originalPath no es un PNG válido.');
  }
  if (original.width != 1080 || original.height != 1080) {
    fail(
      'El logo original debe medir 1080x1080 y mide '
      '${original.width}x${original.height}.',
    );
  }
  _validateSource(original);

  final mask = _extractAlphaMask(original);

  Directory(_brandDir).createSync(recursive: true);
  Directory(_imagesDir).createSync(recursive: true);

  // 1. Copias exactas del original (blanco sobre transparente).
  //    Se escriben byte a byte desde BLOOM.png; nunca al revés.
  _copyExact(_originalPath, '$_brandDir/bloom_logo_original.png');
  _copyExact(_originalPath, '$_brandDir/bloom_logo.png');

  // 2. Logo oscuro para superficies claras (marca #111111 sobre transparente).
  _savePng(
    _compose(
      mask,
      size: _standaloneSize,
      backgroundRgb: 0,
      backgroundOpacity: 0,
      inkRgb: _inkDark,
      markOpacity: 1,
      fraction: _standaloneFraction,
    ),
    '$_brandDir/bloom_logo_dark.png',
  );

  // 3. Primer plano adaptativo: marca oscura sobre fondo transparente,
  //    centrada y dimensionada dentro de la zona segura (66/108 dp).
  _savePng(
    _compose(
      mask,
      size: _standaloneSize,
      backgroundRgb: 0,
      backgroundOpacity: 0,
      inkRgb: _inkDark,
      markOpacity: 1,
      fraction: _foregroundFraction,
    ),
    '$_brandDir/bloom_logo_foreground.png',
  );

  // 4. Icono legado: fondo blanco opaco + marca oscura.
  _savePng(
    _compose(
      mask,
      size: _iconSize,
      backgroundRgb: _bgWhite,
      backgroundOpacity: 1,
      inkRgb: _inkDark,
      markOpacity: 1,
      fraction: _iconFraction,
    ),
    '$_brandDir/bloom_logo_icon.png',
  );

  // 5. Icono monocromático de notificación: marca blanca sobre transparente.
  _savePng(
    _compose(
      mask,
      size: _notificationAssetSize,
      backgroundRgb: 0,
      backgroundOpacity: 0,
      inkRgb: _inkWhite,
      markOpacity: 1,
      fraction: _notificationFraction,
    ),
    '$_brandDir/bloom_notification_icon.png',
  );

  // 6. Recurso Android de notificación (audio_service usa
  //    androidNotificationIcon: 'drawable/ic_stat_bloom').
  for (final entry in _notificationDensities.entries) {
    _savePng(
      _compose(
        mask,
        size: entry.value,
        backgroundRgb: 0,
        backgroundOpacity: 0,
        inkRgb: _inkWhite,
        markOpacity: 1,
        fraction: _notificationFraction,
      ),
      '$_resDir/${entry.key}/ic_stat_bloom.png',
    );
  }

  // 7. Portada de sustitución neutral (misma marca original en gris claro).
  _savePng(
    _compose(
      mask,
      size: _placeholderSize,
      backgroundRgb: _bgPlaceholder,
      backgroundOpacity: 1,
      inkRgb: _inkPlaceholder,
      markOpacity: 1,
      fraction: _placeholderFraction,
    ),
    '$_imagesDir/cover_placeholder.png',
  );

  // El original no debe haber cambiado durante la generación.
  if (_sha256Of(_originalPath) != brandOriginalSha256) {
    fail('El logo original $_originalPath cambió durante la generación.');
  }

  // Validación final de todos los recursos e integraciones.
  final errors = verifyBrandAssets();
  if (errors.isNotEmpty) {
    fail(
      'Los recursos generados no superan la validación:\n'
      '${errors.map((e) => ' - $e').join('\n')}',
    );
  }
  stdout.writeln(
    'Recursos de marca generados y validados desde $_originalPath.',
  );
}

void _validateSource(img.Image original) {
  var visible = 0;
  var transparent = 0;
  var colored = 0;
  for (final pixel in original) {
    if (pixel.a == 0) {
      transparent++;
    } else if (pixel.a > 16) {
      visible++;
      if (pixel.r < 250 || pixel.g < 250 || pixel.b < 250) colored++;
    }
  }
  if (visible == 0) {
    fail('El logo original está completamente transparente.');
  }
  if (transparent == 0) {
    fail('El logo original debería tener fondo transparente.');
  }
  if (colored > 0) {
    fail('El logo original debe ser una marca blanca monocromática.');
  }
}

Never fail(String message) {
  stderr.writeln('ERROR: $message');
  exitCode = 1;
  throw StateError(message);
}
