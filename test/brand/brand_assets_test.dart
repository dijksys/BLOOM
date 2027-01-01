import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/verify_brand_assets.dart';

void main() {
  test('todos los recursos de identidad gráfica son válidos', () {
    final errors = verifyBrandAssets();
    expect(errors, isEmpty, reason: errors.join('\n'));
  });

  test('iconografía Android: icono, roundIcon, adaptativo y notificación', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, contains('android:icon="@mipmap/launcher_icon"'));
    expect(manifest, contains('android:roundIcon="@mipmap/launcher_icon"'));
    expect(manifest, isNot(contains('@mipmap/ic_launcher')));
    expect(manifest, isNot(contains('ic_launcher_round')));

    final launcherXml = File(
      'android/app/src/main/res/mipmap-anydpi-v26/launcher_icon.xml',
    ).readAsStringSync();
    expect(launcherXml, contains('@color/ic_launcher_background'));
    expect(launcherXml, contains('@drawable/ic_launcher_foreground'));
    expect(launcherXml, contains('<monochrome>'));
    expect(launcherXml, contains('@drawable/ic_launcher_monochrome'));

    for (final density in ['-mdpi', '-hdpi', '-xhdpi', '-xxhdpi', '-xxxhdpi']) {
      expect(
        File(
          'android/app/src/main/res/drawable$density/ic_launcher_foreground.png',
        ).existsSync(),
        isTrue,
      );
      expect(
        File(
          'android/app/src/main/res/drawable$density/ic_launcher_monochrome.png',
        ).existsSync(),
        isTrue,
      );
    }
    for (final density in [
      '',
      '-mdpi',
      '-hdpi',
      '-xhdpi',
      '-xxhdpi',
      '-xxxhdpi',
    ]) {
      expect(
        File('android/app/src/main/res/drawable$density/ic_stat_bloom.png')
            .existsSync(),
        isTrue,
      );
    }
    expect(
      File('lib/app/app_initializer.dart').readAsStringSync(),
      contains("androidNotificationIcon: 'drawable/ic_stat_bloom'"),
    );
  });

  test('el logo original y sus copias comparten SHA-256', () {
    expect(File('BLOOM.png').existsSync(), isTrue);
    expect(sha256FileSync('BLOOM.png'), brandOriginalSha256);
    expect(
      sha256FileSync('assets/brand/bloom_logo_original.png'),
      brandOriginalSha256,
    );
    expect(sha256FileSync('assets/brand/bloom_logo.png'), brandOriginalSha256);
  });
}
