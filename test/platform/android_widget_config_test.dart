import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('widget Android: manifiesto, tamaño 2x1 y layout horizontal', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, contains('android.appwidget.action.APPWIDGET_UPDATE'));
    expect(manifest, contains('.BloomPlayerWidgetProvider'));
    expect(manifest, contains('.BloomPlayerWidgetActionReceiver'));
    expect(manifest, contains('resource="@xml/bloom_player_widget_info"'));
    expect(manifest, contains('android:name=".BloomPlayerOverlayActivity"'));
    expect(manifest, contains('android:theme="@style/BloomOverlayTheme"'));
    expect(
      manifest,
      isNot(contains('SYSTEM_ALERT_WINDOW')),
      reason: 'El overlay no usa permisos de superposición',
    );

    final info = File(
      'android/app/src/main/res/xml/bloom_player_widget_info.xml',
    ).readAsStringSync();
    expect(info, contains('android:targetCellWidth="2"'));
    expect(info, contains('android:targetCellHeight="1"'));
    expect(info, contains('android:minWidth="180dp"'));
    expect(info, contains('android:minHeight="72dp"'));
    expect(info, contains('android:updatePeriodMillis="0"'));
    expect(info, contains('android:widgetCategory="home_screen"'));
    expect(
      info,
      contains('android:previewLayout="@layout/bloom_player_widget"'),
    );

    final layout = File(
      'android/app/src/main/res/layout/bloom_player_widget.xml',
    ).readAsStringSync();
    expect(layout, contains('android:orientation="horizontal"'));
    for (final id in [
      'bloom_widget_root',
      'bloom_widget_artwork',
      'bloom_widget_title',
      'bloom_widget_artist',
      'bloom_widget_play_pause',
      'bloom_widget_next',
    ]) {
      expect(layout, contains('@+id/$id'), reason: id);
    }
    expect(layout, isNot(contains('bloom_widget_repeat')));
    expect(layout, isNot(contains('bloom_widget_shuffle')));

    final overlay = File(
      'android/app/src/main/res/layout/activity_bloom_player_overlay.xml',
    ).readAsStringSync();
    for (final id in [
      'bloom_overlay_scrim',
      'bloom_overlay_card',
      'bloom_overlay_close',
      'bloom_overlay_artwork',
      'bloom_overlay_title',
      'bloom_overlay_artist',
      'bloom_overlay_seek',
      'bloom_overlay_elapsed',
      'bloom_overlay_duration',
      'bloom_overlay_technical',
    ]) {
      expect(overlay, contains('@+id/$id'), reason: id);
    }
    expect(overlay, isNot(contains('bloom_overlay_repeat')));
    expect(overlay, isNot(contains('bloom_overlay_shuffle')));

    final styles = File('android/app/src/main/res/values/styles.xml')
        .readAsStringSync();
    expect(styles, contains('name="BloomOverlayTheme"'));
    expect(styles, contains('android:windowIsTranslucent'));
    expect(
      styles,
      contains('android:windowBackground">@android:color/transparent'),
    );

    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('home_widget: ^0.11.0'));
    for (final file in [
      'BloomPlayerWidgetProvider.kt',
      'BloomPlayerWidgetActionReceiver.kt',
      'BloomMediaSessionClient.kt',
      'BloomPlayerOverlayActivity.kt',
      'BloomWidgetBitmapLoader.kt',
    ]) {
      expect(
        File('android/app/src/main/kotlin/com/bloom/bloom/$file').existsSync(),
        isTrue,
        reason: file,
      );
    }
    expect(
      File(
        'android/app/src/main/res/drawable-nodpi/bloom_widget_cover_placeholder.png',
      ).existsSync(),
      isTrue,
    );
  });
}
