import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the manifest declares the shortcut permission some phone makers look for', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync().replaceAll(RegExp('<!--.*?-->', dotAll: true), '');
    expect(manifest, contains('<uses-permission android:name="com.android.launcher.permission.INSTALL_SHORTCUT"/>'));
  });

  test('the manifest lets scheduled reminders appear, and come back after a restart', () {
    // Comments are dropped so that a commented-out entry does not pass.
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync().replaceAll(RegExp('<!--.*?-->', dotAll: true), '');
    expect(manifest, contains('android.permission.RECEIVE_BOOT_COMPLETED'));
    for (final name in ['ScheduledNotificationReceiver', 'ScheduledNotificationBootReceiver']) {
      expect(manifest, contains('android:name="com.dexterous.flutterlocalnotifications.$name"'));
    }
    expect(manifest, contains('android.intent.action.MY_PACKAGE_REPLACED'));
  });
}
