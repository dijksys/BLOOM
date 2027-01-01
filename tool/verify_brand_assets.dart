// Valida la identidad gráfica de BLOOM: integridad del logo original,
// recursos derivados, transparencia, iconos Android, notificación, Ajustes,
// README y ausencia de los iconos antiguos de Flutter.
//
// Uso: dart run tool/verify_brand_assets.dart  (código de salida != 0 si falla)
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;

/// SHA-256 del logo original BLOOM.png (1080x1080 RGBA, marca blanca).
const String brandOriginalSha256 =
    '15d7010332ffbaced7bb679eab4bcd5dc318d9b1b00b9f448ddf393983fa0f99';

const String _originalPath = 'BLOOM.png';
const String _brandDir = 'assets/brand';
const String _imagesDir = 'assets/images';
const String _resDir = 'android/app/src/main/res';

const Map<String, ({int width, int height})> _opaqueLightIconAssets = {
  '$_brandDir/bloom_logo_icon.png': (width: 1024, height: 1024),
  '$_resDir/mipmap-mdpi/launcher_icon.png': (width: 48, height: 48),
  '$_resDir/mipmap-hdpi/launcher_icon.png': (width: 72, height: 72),
  '$_resDir/mipmap-xhdpi/launcher_icon.png': (width: 96, height: 96),
  '$_resDir/mipmap-xxhdpi/launcher_icon.png': (width: 144, height: 144),
  '$_resDir/mipmap-xxxhdpi/launcher_icon.png': (width: 192, height: 192),
};

const Map<String, ({int width, int height})> _darkTransparentAssets = {
  '$_brandDir/bloom_logo_dark.png': (width: 1024, height: 1024),
  '$_brandDir/bloom_logo_foreground.png': (width: 1024, height: 1024),
};

const Map<String, ({int width, int height})> _adaptiveForegroundResources = {
  '$_resDir/drawable-mdpi/ic_launcher_foreground.png': (
    width: 108,
    height: 108,
  ),
  '$_resDir/drawable-hdpi/ic_launcher_foreground.png': (
    width: 162,
    height: 162,
  ),
  '$_resDir/drawable-xhdpi/ic_launcher_foreground.png': (
    width: 216,
    height: 216,
  ),
  '$_resDir/drawable-xxhdpi/ic_launcher_foreground.png': (
    width: 324,
    height: 324,
  ),
  '$_resDir/drawable-xxxhdpi/ic_launcher_foreground.png': (
    width: 432,
    height: 432,
  ),
  '$_resDir/drawable-mdpi/ic_launcher_monochrome.png': (
    width: 108,
    height: 108,
  ),
  '$_resDir/drawable-hdpi/ic_launcher_monochrome.png': (
    width: 162,
    height: 162,
  ),
  '$_resDir/drawable-xhdpi/ic_launcher_monochrome.png': (
    width: 216,
    height: 216,
  ),
  '$_resDir/drawable-xxhdpi/ic_launcher_monochrome.png': (
    width: 324,
    height: 324,
  ),
  '$_resDir/drawable-xxxhdpi/ic_launcher_monochrome.png': (
    width: 432,
    height: 432,
  ),
};

const Map<String, ({int width, int height})> _notificationAssets = {
  '$_brandDir/bloom_notification_icon.png': (width: 512, height: 512),
  '$_resDir/drawable/ic_stat_bloom.png': (width: 96, height: 96),
  '$_resDir/drawable-mdpi/ic_stat_bloom.png': (width: 24, height: 24),
  '$_resDir/drawable-hdpi/ic_stat_bloom.png': (width: 36, height: 36),
  '$_resDir/drawable-xhdpi/ic_stat_bloom.png': (width: 48, height: 48),
  '$_resDir/drawable-xxhdpi/ic_stat_bloom.png': (width: 72, height: 72),
  '$_resDir/drawable-xxxhdpi/ic_stat_bloom.png': (width: 96, height: 96),
};

const Map<String, ({int width, int height})> _whiteTransparentAssets = {
  '$_brandDir/bloom_logo_original.png': (width: 1080, height: 1080),
  '$_brandDir/bloom_logo.png': (width: 1080, height: 1080),
};

const String _placeholderPath = '$_imagesDir/cover_placeholder.png';

/// Proporción del lado mayor de la marca respecto al lienzo en los iconos de
/// launcher (legado, foreground adaptativo y capa monocromática).
const double _launcherMarkFraction = 0.44;
const double _launcherMinScale = 0.41;
const double _launcherMaxScale = 0.47;

String sha256FileSync(String path) =>
    sha256.convert(File(path).readAsBytesSync()).toString();

class _ImageStats {
  _ImageStats(this.width, this.height) : total = width * height;

  final int width;
  final int height;
  final int total;
  int visible = 0;
  int transparent = 0;
  int whiteVisible = 0;
  int darkVisible = 0;
  int lightOpaque = 0;
  int placeholderInk = 0;

  // Caja de la marca (píxeles con alfa y distintos del fondo blanco).
  int minX = 1 << 30;
  int minY = 1 << 30;
  int maxX = -1;
  int maxY = -1;

  double fraction(int count) => count / total;

  bool get hasMark => maxX >= minX && maxY >= minY;

  int get markWidth => hasMark ? maxX - minX + 1 : 0;

  int get markHeight => hasMark ? maxY - minY + 1 : 0;

  /// Lado mayor de la marca dividido entre el lado mayor del lienzo.
  double get markScale {
    if (!hasMark) return 0;
    final side = markWidth > markHeight ? markWidth : markHeight;
    final canvasSide = width > height ? width : height;
    return side / canvasSide;
  }
}

_ImageStats? _analyze(String path, List<String> errors) {
  final file = File(path);
  if (!file.existsSync()) {
    errors.add('Falta el recurso: $path');
    return null;
  }
  final image = img.decodePng(file.readAsBytesSync());
  if (image == null) {
    errors.add('No es un PNG válido: $path');
    return null;
  }
  if (image.numChannels != 4) {
    errors.add('El PNG debe tener canal alfa (RGBA): $path');
    return null;
  }
  final stats = _ImageStats(image.width, image.height);
  for (final pixel in image) {
    final a = pixel.a.toInt();
    final r = pixel.r.toInt();
    final g = pixel.g.toInt();
    final b = pixel.b.toInt();
    if (a == 0) stats.transparent++;
    if (a > 16) {
      stats.visible++;
      if (r >= 250 && g >= 250 && b >= 250) stats.whiteVisible++;
      if (r <= 0x20 && g <= 0x20 && b <= 0x20) stats.darkVisible++;
      if (r >= 0xC0 &&
          r <= 0xE8 &&
          g >= 0xC0 &&
          g <= 0xE8 &&
          b >= 0xC0 &&
          b <= 0xE8) {
        stats.placeholderInk++;
      }
    }
    if (a > 8 && (r < 250 || g < 250 || b < 250)) {
      if (pixel.x < stats.minX) stats.minX = pixel.x;
      if (pixel.x > stats.maxX) stats.maxX = pixel.x;
      if (pixel.y < stats.minY) stats.minY = pixel.y;
      if (pixel.y > stats.maxY) stats.maxY = pixel.y;
    }
    if (a == 255 && r >= 0xF0 && g >= 0xF0 && b >= 0xF0) {
      stats.lightOpaque++;
    }
  }
  return stats;
}

bool _checkDimensions(
  String path,
  _ImageStats stats,
  ({int width, int height}) expected,
  List<String> errors,
) {
  if (stats.width != expected.width || stats.height != expected.height) {
    errors.add(
      '$path mide ${stats.width}x${stats.height} y se esperaban '
      '${expected.width}x${expected.height}',
    );
    return false;
  }
  return true;
}

void _checkTransparentWhite(
  String root,
  String rel,
  ({int width, int height}) expected,
  List<String> errors, {
  double minVisible = 0.02,
}) {
  final path = '$root/$rel';
  final stats = _analyze(path, errors);
  if (stats == null) return;
  _checkDimensions(rel, stats, expected, errors);
  if (stats.visible == 0) {
    errors.add('$rel está completamente transparente (sin marca visible)');
    return;
  }
  if (stats.fraction(stats.visible) < minVisible) {
    errors.add('$rel tiene muy pocos píxeles visibles (${stats.visible})');
  }
  if (stats.transparent == 0) {
    errors.add('$rel debería conservar fondo transparente');
  }
  if (stats.whiteVisible != stats.visible) {
    errors.add('$rel debe ser una marca blanca monocromática');
  }
}

void _checkTransparentDark(
  String root,
  String rel,
  ({int width, int height}) expected,
  List<String> errors, {
  double minVisible = 0.04,
}) {
  final path = '$root/$rel';
  final stats = _analyze(path, errors);
  if (stats == null) return;
  _checkDimensions(rel, stats, expected, errors);
  if (stats.visible == 0) {
    errors.add('$rel está completamente transparente (sin marca visible)');
    return;
  }
  if (stats.fraction(stats.visible) < minVisible) {
    errors.add('$rel tiene muy pocos píxeles visibles (${stats.visible})');
  }
  if (stats.transparent == 0) {
    errors.add('$rel debería conservar fondo transparente');
  }
  if (stats.darkVisible != stats.visible) {
    errors.add('$rel debe ser una marca oscura (#111111) monocromática');
  }
}

void _checkOpaqueLightIcon(
  String root,
  String rel,
  ({int width, int height}) expected,
  List<String> errors,
) {
  final path = '$root/$rel';
  final stats = _analyze(path, errors);
  if (stats == null) return;
  _checkDimensions(rel, stats, expected, errors);
  if (stats.transparent > 0) {
    errors.add('$rel debe ser opaco (fondo claro sin transparencia)');
  }
  if (stats.fraction(stats.lightOpaque) < 0.40) {
    errors.add('$rel no tiene un fondo claro suficiente (¿icono negro?)');
  }
  if (stats.fraction(stats.darkVisible) < 0.04) {
    errors.add('$rel no contiene una marca oscura visible');
  }
}

void _checkMarkScale(String root, String rel, List<String> errors) {
  final stats = _analyze('$root/$rel', errors);
  if (stats == null) return;
  if (!stats.hasMark) {
    errors.add('$rel no tiene una marca visible para medir su proporción');
    return;
  }
  final scale = stats.markScale;
  if (scale < _launcherMinScale || scale > _launcherMaxScale) {
    errors.add(
      '$rel: la marca ocupa ${(scale * 100).toStringAsFixed(1)} % del lienzo '
      '(${stats.markWidth}x${stats.markHeight}); se esperaba ~'
      '${(_launcherMarkFraction * 100).round()} % '
      '(${(_launcherMinScale * 100).round()}–'
      '${(_launcherMaxScale * 100).round()} %)',
    );
  }
}

List<String> verifyBrandAssets({String root = '.'}) {
  final errors = <String>[];
  String p(String rel) => '$root/$rel';

  // 1. El logo original permanece intacto.
  final originalFile = File(p(_originalPath));
  if (!originalFile.existsSync()) {
    errors.add('Falta el logo original $_originalPath');
  } else {
    final hash = sha256FileSync(p(_originalPath));
    if (hash != brandOriginalSha256) {
      errors.add(
        '$_originalPath fue modificado: SHA-256 $hash != $brandOriginalSha256',
      );
    }
    final image = img.decodePng(originalFile.readAsBytesSync());
    if (image == null) {
      errors.add('$_originalPath no es un PNG válido');
    } else if (image.width != 1080 || image.height != 1080) {
      errors.add(
        '$_originalPath debe medir 1080x1080 y mide '
        '${image.width}x${image.height}',
      );
    } else {
      final stats = _statsOf(image);
      if (stats.visible == 0) {
        errors.add('$_originalPath está completamente transparente');
      }
      if (stats.whiteVisible != stats.visible) {
        errors.add('$_originalPath debe ser una marca blanca monocromática');
      }
      if (stats.transparent == 0) {
        errors.add('$_originalPath debe conservar su fondo transparente');
      }
    }
  }

  // 2. Copias exactas del original con el mismo SHA-256.
  for (final rel in _whiteTransparentAssets.keys) {
    final file = File(p(rel));
    if (!file.existsSync()) {
      errors.add('Falta el recurso: $rel');
      continue;
    }
    final hash = sha256FileSync(p(rel));
    if (hash != brandOriginalSha256) {
      errors.add(
        '$rel no es copia exacta de $_originalPath (SHA-256 distinto)',
      );
    }
    _checkTransparentWhite(
      root,
      rel,
      _whiteTransparentAssets[rel]!,
      errors,
      minVisible: 0.10,
    );
  }

  // 3-4. Recursos derivados: existencia, dimensiones, contenido y alfa.
  _darkTransparentAssets.forEach((rel, expected) {
    _checkTransparentDark(root, rel, expected, errors);
  });
  _adaptiveForegroundResources.forEach((rel, expected) {
    _checkTransparentDark(root, rel, expected, errors, minVisible: 0.03);
  });
  _notificationAssets.forEach((rel, expected) {
    _checkTransparentWhite(root, rel, expected, errors, minVisible: 0.05);
  });
  _opaqueLightIconAssets.forEach((rel, expected) {
    _checkOpaqueLightIcon(root, rel, expected, errors);
    _checkMarkScale(root, rel, errors);
  });

  // 4b. Proporción de la marca en los iconos de launcher: el icono legado,
  // el foreground adaptativo, su copia de assets y la capa monocromática deben
  // compartir la misma escala visual (~44 % del lienzo).
  _checkMarkScale(root, '$_brandDir/bloom_logo_foreground.png', errors);
  for (final rel in _adaptiveForegroundResources.keys) {
    _checkMarkScale(root, rel, errors);
  }

  // Portada de sustitución neutral.
  final placeholderStats = _analyze(p(_placeholderPath), errors);
  if (placeholderStats != null) {
    _checkDimensions(_placeholderPath, placeholderStats, (
      width: 600,
      height: 600,
    ), errors);
    if (placeholderStats.transparent > 0) {
      errors.add('$_placeholderPath debe ser opaco');
    }
    if (placeholderStats.fraction(placeholderStats.lightOpaque) < 0.40) {
      errors.add('$_placeholderPath debe tener fondo claro #F5F5F5');
    }
    if (placeholderStats.fraction(placeholderStats.placeholderInk) < 0.02) {
      errors.add('$_placeholderPath no contiene la marca gris de sustitución');
    }
  }

  // 5. Configuración del launcher adaptativo.
  final launcherXml = File(p('$_resDir/mipmap-anydpi-v26/launcher_icon.xml'));
  if (!launcherXml.existsSync()) {
    errors.add('Falta $_resDir/mipmap-anydpi-v26/launcher_icon.xml');
  } else {
    final xml = launcherXml.readAsStringSync();
    for (final token in [
      '@color/ic_launcher_background',
      '@drawable/ic_launcher_foreground',
      '<monochrome>',
      '@drawable/ic_launcher_monochrome',
    ]) {
      if (!xml.contains(token)) {
        errors.add('launcher_icon.xml no contiene $token');
      }
    }
  }

  final colorsFile = File(p('$_resDir/values/colors.xml'));
  if (!colorsFile.existsSync()) {
    errors.add('Falta $_resDir/values/colors.xml');
  } else {
    final contents = colorsFile.readAsStringSync();
    final match = RegExp(
      r'name="ic_launcher_background">\s*(#[0-9A-Fa-f]{6})\s*<',
    ).firstMatch(contents);
    if (match == null) {
      errors.add('colors.xml no define ic_launcher_background');
    } else {
      final color = match.group(1)!.toUpperCase();
      if (color != '#FFFFFF' && color != '#F5F5F5') {
        errors.add(
          'ic_launcher_background debe ser blanco o #F5F5F5 y es $color',
        );
      }
    }
  }

  final pubspecFile = File(p('pubspec.yaml'));
  if (!pubspecFile.existsSync()) {
    errors.add('Falta pubspec.yaml');
  } else {
    final contents = pubspecFile.readAsStringSync();
    final index = contents.indexOf('flutter_launcher_icons:');
    final block = index < 0 ? '' : contents.substring(index);
    for (final expected in [
      'android: "launcher_icon"',
      'image_path: "assets/brand/bloom_logo_icon.png"',
      'adaptive_icon_background: "#FFFFFF"',
      'adaptive_icon_foreground: "assets/brand/bloom_logo_foreground.png"',
      'adaptive_icon_monochrome:',
    ]) {
      if (!block.contains(expected)) {
        errors.add(
          'pubspec.yaml (flutter_launcher_icons) no contiene $expected',
        );
      }
    }
  }

  // 6. Manifiesto y ausencia de los iconos antiguos de Flutter.
  final manifestFile = File(p('android/app/src/main/AndroidManifest.xml'));
  if (!manifestFile.existsSync()) {
    errors.add('Falta android/app/src/main/AndroidManifest.xml');
  } else {
    final manifest = manifestFile.readAsStringSync();
    if (!manifest.contains('android:icon="@mipmap/launcher_icon"')) {
      errors.add('El manifiesto no usa android:icon="@mipmap/launcher_icon"');
    }
    if (!manifest.contains('android:roundIcon="@mipmap/launcher_icon"')) {
      errors.add(
        'El manifiesto no usa android:roundIcon="@mipmap/launcher_icon"',
      );
    }
    if (manifest.contains('@mipmap/ic_launcher')) {
      errors.add('El manifiesto sigue referenciando @mipmap/ic_launcher');
    }
  }

  final resDirectory = Directory(p(_resDir));
  if (resDirectory.existsSync()) {
    for (final entity in resDirectory.listSync(recursive: true)) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (name == 'ic_launcher.png' ||
          name == 'ic_launcher.webp' ||
          name == 'ic_launcher.jpg') {
        errors.add(
          'Icono obsoleto de Flutter presente: '
          '${entity.path.replaceFirst('$root/', '')}',
        );
      }
    }
  }

  // 7. Integración en la app: notificación y Ajustes.
  final initializer = File(p('lib/app/app_initializer.dart'));
  if (!initializer.existsSync() ||
      !initializer.readAsStringSync().contains(
        "androidNotificationIcon: 'drawable/ic_stat_bloom'",
      )) {
    errors.add(
      'app_initializer.dart debe configurar '
      "androidNotificationIcon: 'drawable/ic_stat_bloom'",
    );
  }
  final settingsPage = File(
    p('lib/features/settings/presentation/settings_page.dart'),
  );
  if (!settingsPage.existsSync() ||
      !settingsPage.readAsStringSync().contains(
        "'assets/brand/bloom_logo_dark.png'",
      )) {
    errors.add('settings_page.dart debe usar assets/brand/bloom_logo_dark.png');
  }

  // 8. README: encabezado con <picture> para tema claro/oscuro y recursos
  //    referenciados existentes.
  final readmeFile = File(p('README.md'));
  if (!readmeFile.existsSync()) {
    errors.add('Falta README.md');
  } else {
    final readme = readmeFile.readAsStringSync();
    for (final token in [
      '<picture>',
      'prefers-color-scheme: dark',
      'prefers-color-scheme: light',
      'srcset="BLOOM.png"',
      'src="assets/brand/bloom_logo_dark.png"',
    ]) {
      if (!readme.contains(token)) {
        errors.add('README.md no contiene $token');
      }
    }
    final refs = <String>{};
    for (final match in RegExp(
      r'''(?:src|srcset)="([^"]+)"''',
    ).allMatches(readme)) {
      for (final token in match.group(1)!.split(RegExp(r'\s+'))) {
        final value = token.trim();
        if (value.isEmpty ||
            value.startsWith('http://') ||
            value.startsWith('https://') ||
            value.startsWith('data:')) {
          continue;
        }
        refs.add(value);
      }
    }
    for (final match in RegExp(r'!\[[^\]]*\]\(([^)\s]+)').allMatches(readme)) {
      final value = match.group(1)!;
      if (!value.startsWith('http://') &&
          !value.startsWith('https://') &&
          !value.startsWith('data:')) {
        refs.add(value);
      }
    }
    for (final ref in refs) {
      final normalized = ref.split('#').first.split('?').first;
      if (!File(p(normalized)).existsSync()) {
        errors.add('README.md referencia un recurso inexistente: $ref');
      }
    }
  }

  return errors;
}

_ImageStats _statsOf(img.Image image) {
  final stats = _ImageStats(image.width, image.height);
  for (final pixel in image) {
    final a = pixel.a.toInt();
    final r = pixel.r.toInt();
    final g = pixel.g.toInt();
    final b = pixel.b.toInt();
    if (a == 0) stats.transparent++;
    if (a > 16) {
      stats.visible++;
      if (r >= 250 && g >= 250 && b >= 250) stats.whiteVisible++;
      if (r <= 0x20 && g <= 0x20 && b <= 0x20) stats.darkVisible++;
    }
  }
  return stats;
}

void main() {
  final errors = verifyBrandAssets();
  if (errors.isEmpty) {
    stdout.writeln('Identidad gráfica válida: todos los recursos verificados.');
    return;
  }
  stderr.writeln('Se encontraron ${errors.length} problema(s):');
  for (final error in errors) {
    stderr.writeln(' - $error');
  }
  exitCode = 1;
}
