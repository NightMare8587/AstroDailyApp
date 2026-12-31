import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const me = BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', birthTime: '07:45', placeName: 'Pune, Maharashtra', moonSign: 4);
Finder k(String key) => find.byKey(ValueKey(key));

Future<FakeApi> openMe(WidgetTester tester, {FakeApi? api, FakePush? push, Map<String, Object> prefs = const {}}) async {
  final a = api ?? FakeApi();
  a.profiles.add(me);
  await pumpApp(tester, api: a, prefs: prefs, overrides: [if (push != null) pushServiceProvider.overrideWithValue(push)]);
  await tester.tap(k('tab-4'));
  await tester.pumpAndSettle();
  return a;
}

bool switchOn(WidgetTester tester) => tester.widget<Switch>(k('me-transit-alerts')).value;

/// Scrolls a row to the middle of the Me page, clear of the bars at the bottom.
Future<void> centre(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(tester.element(finder), alignment: .5);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('without push on this phone the switch is not shown', (tester) async {
    await openMe(tester);
    expect(k('me-transit-alerts'), findsNothing);
  });

  testWidgets('Offers reads and saves the account preference without phone permission', (tester) async {
    final api = FakeApi()..offersOnFlag = false;
    await openMe(tester, api: api, prefs: {'lang': 'hi'});
    final offers = k('me-offers');
    await tester.scrollUntilVisible(offers, 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(find.text('ऑफ़र'), findsOneWidget);
    expect(tester.widget<Switch>(offers).value, isFalse);
    await tester.tap(offers);
    await tester.pumpAndSettle();
    expect(api.offersOnFlag, isTrue);
    expect(tester.widget<Switch>(offers).value, isTrue);
    await tester.tap(offers);
    await tester.pumpAndSettle();
    expect(api.offersOnFlag, isFalse);
    expect(tester.widget<Switch>(offers).value, isFalse);
    expect(analyticsLog.events.where((e) => e.startsWith('offers_toggled')), [
      'offers_toggled {on: 1}',
      'offers_toggled {on: 0}',
    ]);
  });

  testWidgets('turning it on asks the phone, registers the token and tells the server', (tester) async {
    final push = FakePush();
    final api = await openMe(tester, push: push);
    await centre(tester, k('me-transit-alerts'));
    expect(find.text('Planet change alerts'), findsOneWidget);
    expect(switchOn(tester), isFalse);
    await tester.tap(k('me-transit-alerts'));
    await tester.pumpAndSettle();
    expect(push.asked, 1);
    expect(analyticsLog.events, containsAllInOrder([
      'notification_permission {granted: 1}',
      'reminder_set {kind: transit_alerts}',
    ]));
    expect(analyticsLog.props['notifications'], 'on');
    expect(api.registeredTokens, [FakePush.token]);
    expect(api.transitOn, isTrue);
    expect(switchOn(tester), isTrue);
    await tester.tap(k('me-transit-alerts'));
    await tester.pumpAndSettle();
    expect(api.transitOn, isFalse);
    expect(switchOn(tester), isFalse);
  });

  testWidgets('refusing the permission leaves it off, says why, and tells the server nothing', (tester) async {
    final push = FakePush(allowed: false);
    final api = await openMe(tester, push: push);
    await centre(tester, k('me-transit-alerts'));
    await tester.tap(k('me-transit-alerts'));
    await tester.pumpAndSettle();
    expect(k('alerts-denied'), findsOneWidget);
    expect(analyticsLog.events, contains('notification_permission {granted: 0}'));
    expect(analyticsLog.events.where((e) => e.startsWith('reminder_set')), isEmpty);
    expect(analyticsLog.props['notifications'], 'off');
    expect(api.registeredTokens, isEmpty);
    expect(api.transitOn, isFalse);
    expect(switchOn(tester), isFalse);
  });

  testWidgets('a server failure leaves the switch as it was and says so', (tester) async {
    final api = FakeApi()..alertsFail = true;
    await openMe(tester, api: api, push: FakePush());
    await centre(tester, k('me-transit-alerts'));
    await tester.tap(k('me-transit-alerts'));
    await tester.pumpAndSettle();
    expect(k('alerts-error'), findsOneWidget);
    expect(switchOn(tester), isFalse);
  });

  testWidgets('when it is already on the switch shows on and the token is refreshed on the server', (tester) async {
    final api = FakeApi()..transitOn = true;
    await openMe(tester, api: api, push: FakePush());
    await tester.ensureVisible(k('me-transit-alerts'));
    expect(switchOn(tester), isTrue);
    expect(api.registeredTokens.toSet(), {FakePush.token}); // the same phone, registered again
  });

  testWidgets('in Hindi the label is in Hindi', (tester) async {
    await openMe(tester, push: FakePush(), prefs: {'lang': 'hi'});
    await tester.ensureVisible(k('me-transit-alerts'));
    expect(find.text('ग्रह परिवर्तन अलर्ट'), findsOneWidget);
  });

  group('tips and reminders', () {
    bool tipsOn(WidgetTester tester) => tester.widget<Switch>(k('me-extra-tips')).value;

    testWidgets('on by default, and the person can switch it off and on', (tester) async {
      final push = FakePush();
      final api = await openMe(tester, push: push);
      await tester.scrollUntilVisible(k('me-extra-tips'), 200, scrollable: find.byType(Scrollable).first);
      await tester.pump();
      expect(find.text('Tips and reminders'), findsOneWidget);
      expect(tipsOn(tester), isTrue);
      await tester.tap(k('me-extra-tips'));
      await tester.pumpAndSettle();
      expect(api.extraOn, isFalse);
      expect(tipsOn(tester), isFalse);
      await tester.tap(k('me-extra-tips'));
      await tester.pumpAndSettle();
      expect(api.extraOn, isTrue);
      expect(tipsOn(tester), isTrue);
    });

    testWidgets('a server failure leaves it as it was and says so', (tester) async {
      final api = FakeApi()..alertsFail = true;
      await openMe(tester, api: api, push: FakePush());
      await tester.scrollUntilVisible(k('me-extra-tips'), 200, scrollable: find.byType(Scrollable).first);
      await tester.pump();
      await tester.tap(k('me-extra-tips'));
      await tester.pumpAndSettle();
      expect(k('tips-error'), findsOneWidget);
      expect(tipsOn(tester), isTrue);
    });
  });
}
