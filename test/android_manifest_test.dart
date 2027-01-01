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

  test('the advertising ID is allowed, and nothing reads it or records anything at startup', () {
    // Comments are dropped so that a commented-out entry does not pass.
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync().replaceAll(RegExp('<!--.*?-->', dotAll: true), '');
    expect(manifest, contains('<uses-permission android:name="com.google.android.gms.permission.AD_ID"/>'));
    expect(RegExp(r'permission\.AD_ID"').allMatches(manifest), hasLength(1)); // no second entry that removes it
    expect(manifest, contains('<uses-permission android:name="android.permission.ACCESS_ADSERVICES_AD_ID" tools:node="remove"/>'));
    for (final name in [
      'com.facebook.sdk.AutoInitEnabled',
      'com.facebook.sdk.AutoLogAppEventsEnabled',
      'com.facebook.sdk.AdvertiserIDCollectionEnabled',
      'firebase_analytics_collection_enabled',
      'firebase_crashlytics_collection_enabled',
      'google_analytics_adid_collection_enabled',
    ]) {
      expect(manifest, contains('<meta-data android:name="$name" android:value="false" />'), reason: name);
    }
  });
}
