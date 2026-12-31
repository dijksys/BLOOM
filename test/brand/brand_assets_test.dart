import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/verify_brand_assets.dart';

void main() {
  test('todos los recursos de identidad gráfica son válidos', () {
    final errors = verifyBrandAssets();
    expect(errors, isEmpty, reason: errors.join('\n'));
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
