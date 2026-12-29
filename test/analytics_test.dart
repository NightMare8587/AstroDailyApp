import 'package:astrodaily/core/analytics/analytics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'auth_test.dart' show newUser, consentedUser;
import 'helpers.dart';

void main() {
  group('a started trial, for Meta', () {
    late List<MethodCall> calls;
    setUp(() {
      calls = [];
      final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
      const channel = MethodChannel('flutter.oddbit.id/facebook_app_events');
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    });
    List<Map<Object?, Object?>> sent() => [for (final c in calls) if (c.method == 'logEvent') c.arguments as Map<Object?, Object?>];

    test('is the standard event with the price, after the SDK has started, and nothing else', () async {
      final service = FirebaseAnalyticsService();
      await service.setCollecting(true);
      service.metaTrialStarted(price: 299, currency: 'INR');
      await pumpEventQueue();
      expect(calls.last.method, 'logEvent'); // after everything that starts the SDK
      final event = sent().single;
      expect(event['name'], 'StartTrial');
      expect(event['_valueToSum'], 299);
      final params = event['parameters'] as Map;
      expect(params.keys, unorderedEquals(['fb_currency', 'fb_order_id']));
      expect(params['fb_currency'], 'INR');
      expect(params['fb_order_id'], matches(RegExp(r'^[0-9a-f]{16}$')));
    });

    test('is not sent before consent, or once the person has signed out', () async {
      final service = FirebaseAnalyticsService();
      service.metaTrialStarted(price: 299, currency: 'INR');
      await service.setCollecting(true);
      ConsentAnalytics(service, () => false).metaTrialStarted(price: 299, currency: 'INR');
      service.metaTrialStarted(price: 299, currency: 'INR'); // waits for the SDK to start
      await service.setCollecting(false);
      service.metaTrialStarted(price: 299, currency: 'INR');
      await pumpEventQueue();
      expect(sent(), isEmpty);
    });
  });

  testWidgets('switching tabs is recorded', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4});
    await tester.tap(find.byKey(const ValueKey('tab-3')));
    await tester.pumpAndSettle();
    expect(analyticsLog.events, contains('tab_view {tab: sounds}'));
  });

  testWidgets('playing a sound and setting its timer are recorded, without anything personal', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4});
    await tester.tap(find.byKey(const ValueKey('tab-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('scene-sleep')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('timer-15')));
    await tester.pump();
    expect(analyticsLog.events, contains('sound_play {sound: noise:brown, kind: scene}'));
    expect(analyticsLog.events, contains('sound_timer {minutes: 15}'));
  });

  testWidgets('collection is off on the launch screen, off for an account that has not agreed, on once it has', (tester) async {
    await pumpAuthApp(tester, prefs: {'rashi': 4}, api: FakeApi()..loginResult = consentedUser);
    expect(analyticsLog.collecting, isFalse); // nobody has agreed to anything yet
    await tester.tap(find.byKey(const ValueKey('sign-in')));
    await tester.pumpAndSettle();
    expect(analyticsLog.collecting, isTrue); // the account has agreed
    expect(analyticsLog.events, contains('login {method: google}'));
  });

  testWidgets('a new account is not collected until it finishes setup', (tester) async {
    await pumpAuthApp(tester, prefs: {'rashi': 4}, api: FakeApi()..loginResult = newUser);
    await tester.tap(find.byKey(const ValueKey('sign-in')));
    await tester.pumpAndSettle();
    expect(analyticsLog.collecting, isFalse);
    expect(analyticsLog.events, isEmpty);
    expect(analyticsLog.props, isEmpty);
  });
}
