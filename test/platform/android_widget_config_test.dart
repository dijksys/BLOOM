import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('widget Android: manifiesto, tamaño 2x1 y layout informativo', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, contains('android.appwidget.action.APPWIDGET_UPDATE'));
    expect(manifest, contains('.BloomPlayerWidgetProvider'));
    expect(manifest, isNot(contains('BloomPlayerWidgetActionReceiver')));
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
    ]) {
      expect(layout, contains('@+id/$id'), reason: id);
    }
    for (final removed in [
      'bloom_widget_play_pause',
      'bloom_widget_next',
      'bloom_widget_previous',
      'bloom_widget_repeat',
      'bloom_widget_shuffle',
    ]) {
      expect(layout, isNot(contains(removed)), reason: removed);
    }
    expect(layout, contains('layout_width="0dp"'));
    expect(layout, contains('layout_weight="1"'));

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
      'bloom_overlay_previous',
      'bloom_overlay_play_pause',
      'bloom_overlay_next',
    ]) {
      expect(overlay, contains('@+id/$id'), reason: id);
    }
    expect(overlay, isNot(contains('bloom_overlay_repeat')));
    expect(overlay, isNot(contains('bloom_overlay_shuffle')));
    expect(overlay, contains('@drawable/ic_widget_previous'));
    expect(overlay, contains('@drawable/bg_bloom_overlay_play_button'));

    final strings = File('android/app/src/main/res/values/strings.xml')
        .readAsStringSync();
    for (final name in [
      'bloom_overlay_previous',
      'bloom_overlay_play',
      'bloom_overlay_pause',
      'bloom_overlay_next',
      'bloom_widget_open',
    ]) {
      expect(strings, contains('name="$name"'), reason: name);
    }

    final provider = File(
      'android/app/src/main/kotlin/com/bloom/bloom/BloomPlayerWidgetProvider.kt',
    ).readAsStringSync();
    expect(
      provider,
      contains('setOnClickPendingIntent(R.id.bloom_widget_root, openPending)'),
    );
    expect(
      'setOnClickPendingIntent('.allMatches(provider).length,
      1,
      reason: 'El widget solo tiene el PendingIntent de apertura',
    );
    for (final removed in [
      'bloom_widget_play_pause',
      'bloom_widget_next',
      'ACTION_PLAY_PAUSE',
      'REQUEST_PLAY_PAUSE',
      'REQUEST_NEXT',
      'syncFromSession',
    ]) {
      expect(provider, isNot(contains(removed)), reason: removed);
    }

    final activity = File(
      'android/app/src/main/kotlin/com/bloom/bloom/BloomPlayerOverlayActivity.kt',
    ).readAsStringSync();
    for (final expected in [
      'positionCardFromWidgetSource',
      'intent?.sourceBounds',
      'skipToPrevious()',
      'skipToNext()',
      'updateTransportControls',
      'transportControls?.pause()',
      'transportControls?.play()',
    ]) {
      expect(activity, contains(expected), reason: expected);
    }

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
        'android/app/src/main/kotlin/com/bloom/bloom/BloomPlayerWidgetActionReceiver.kt',
      ).existsSync(),
      isFalse,
    );
    for (final resource in [
      'android/app/src/main/res/drawable-nodpi/bloom_widget_cover_placeholder.png',
      'android/app/src/main/res/drawable/ic_widget_previous.xml',
      'android/app/src/main/res/drawable/bg_bloom_overlay_play_button.xml',
    ]) {
      expect(File(resource).existsSync(), isTrue, reason: resource);
    }
  });
}
