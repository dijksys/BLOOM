// Genera los recursos derivados del logo ORIGINAL de BLOOM (BLOOM.png,
// 1080x1080, marca blanca con transparencia), conservado sin cambios en
// assets/brand/bloom_logo_original.png.
//
// Uso: dart run tool/generate_brand_assets.dart
import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart' as img;

const _black = 0xFF111111;
const _white = 0xFFFFFFFF;
const _placeholderBg = 0xFFF5F5F5;
const _placeholderInk = 0xFFD4D4D4;

img.Image _loadOriginal() {
  final file = File('assets/brand/bloom_logo_original.png');
  if (!file.existsSync()) {
    throw StateError(
      'Falta assets/brand/bloom_logo_original.png (logo original)',
    );
  }
  return img.decodePng(file.readAsBytesSync())!;
}

({int x, int y, int width, int height}) _opaqueBounds(img.Image image) {
  var minX = image.width, minY = image.height, maxX = 0, maxY = 0;
  for (final pixel in image) {
    if (pixel.a > 8) {
      if (pixel.x < minX) minX = pixel.x;
      if (pixel.x > maxX) maxX = pixel.x;
      if (pixel.y < minY) minY = pixel.y;
      if (pixel.y > maxY) maxY = pixel.y;
    }
  }
  return (x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1);
}

/// Dibuja la marca original (usando su canal alfa) centrada en un lienzo
/// cuadrado, escalada para ocupar [fraction] del lado.
img.Image _compose(
  img.Image original, {
  required int size,
  required int background,
  required int ink,
  required double fraction,
  bool useBackgroundInk = false,
}) {
  final bounds = _opaqueBounds(original);
  final cropped = img.copyCrop(
    original,
    x: bounds.x,
    y: bounds.y,
    width: bounds.width,
    height: bounds.height,
  );
  final maxSide = math.max(cropped.width, cropped.height);
  final target = (size * fraction).round();
  final scale = target / maxSide;
  final newW = math.max(1, (cropped.width * scale).round());
  final newH = math.max(1, (cropped.height * scale).round());
  final resized = img.copyResize(
    cropped,
    width: newW,
    height: newH,
    interpolation: img.Interpolation.cubic,
  );

  final canvas = img.Image(width: size, height: size, numChannels: 4);
  img.fill(
    canvas,
    color: img.ColorRgba8(
      (background >> 16) & 0xFF,
      (background >> 8) & 0xFF,
      background & 0xFF,
      useBackgroundInk ? 0 : (background >> 24) & 0xFF,
    ),
  );
  final offsetX = (size - newW) ~/ 2;
  final offsetY = (size - newH) ~/ 2;
  final inkR = (ink >> 16) & 0xFF;
  final inkG = (ink >> 8) & 0xFF;
  final inkB = ink & 0xFF;
  final inkA = useBackgroundInk ? 255 : (background >> 24) & 0xFF;
  for (final pixel in resized) {
    final alpha = (pixel.a / 255.0) * (inkA / 255.0);
    if (alpha <= 0) continue;
    final existing = canvas.getPixel(offsetX + pixel.x, offsetY + pixel.y);
    final inv = 1 - alpha;
    final outA = alpha + existing.aNormalized * inv;
    if (outA <= 0) continue;
    final r = (inkR * alpha + existing.r * existing.aNormalized * inv) / outA;
    final g = (inkG * alpha + existing.g * existing.aNormalized * inv) / outA;
    final b = (inkB * alpha + existing.b * existing.aNormalized * inv) / outA;
    canvas.setPixelRgba(
      offsetX + pixel.x,
      offsetY + pixel.y,
      r.round(),
      g.round(),
      b.round(),
      (outA * 255).round(),
    );
  }
  return canvas;
}

void _save(img.Image image, String path) {
  File(path).writeAsBytesSync(img.encodePng(image));
}

void main() {
  Directory('assets/brand').createSync(recursive: true);
  Directory('assets/images').createSync(recursive: true);
  final original = _loadOriginal();

  // Copia exacta del logo original para la interfaz (blanco sobre transparente).
  File('assets/brand/bloom_logo_original.png')
      .copySync('assets/brand/bloom_logo.png');

  // Icono legado: fondo negro #111111 con la marca blanca original.
  _save(
    _compose(
      original,
      size: 1024,
      background: _black,
      ink: _white,
      fraction: 0.56,
    ),
    'assets/brand/bloom_logo_icon.png',
  );

  // Primer plano adaptativo: marca blanca centrada dentro de la zona segura.
  _save(
    _compose(
      original,
      size: 1024,
      background: 0x00000000,
      ink: _white,
      fraction: 0.55,
    ),
    'assets/brand/bloom_logo_foreground.png',
  );

  // Portada de sustitución neutral: misma marca original en gris claro.
  _save(
    _compose(
      original,
      size: 600,
      background: _placeholderBg,
      ink: _placeholderInk,
      fraction: 0.5,
    ),
    'assets/images/cover_placeholder.png',
  );

  stdout.writeln('Recursos de marca generados desde el logo original.');
}
