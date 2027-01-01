import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const me = BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', birthTime: '07:45', placeName: 'Pune, Maharashtra', moonSign: 4);
Finder k(String key) => find.byKey(ValueKey(key));

Future<FakeApi> openMe(WidgetTester tester, {FakeApi? api, FakePush? push}) async {
  final a = api ?? FakeApi();
  a.profiles.add(me);
  await pumpApp(tester, api: a, overrides: [if (push != null) pushServiceProvider.overrideWithValue(push)]);
  await tester.tap(k('tab-4'));
  await tester.pumpAndSettle();
  return a;
}

bool switchOn(WidgetTester tester) => tester.widget<Switch>(k('me-daily-reminder')).value;

void main() {
  testWidgets('without push on this phone the reminder is not shown', (tester) async {
    await openMe(tester);
    expect(k('me-daily-reminder'), findsNothing);
  });

  testWidgets('turning it on asks the phone once, registers the token, tells the server and shows the time', (tester) async {
    final push = FakePush();
    final api = await openMe(tester, push: push);
    await tester.ensureVisible(k('me-daily-reminder'));
    expect(find.text('Daily reminder'), findsOneWidget);
    expect(switchOn(tester), isFalse);
    expect(k('me-daily-time'), findsNothing); // the time only matters once it is on
    await tester.tap(k('me-daily-reminder'));
    await tester.pumpAndSettle();
    expect(push.asked, 1);
    expect(api.registeredTokens, [FakePush.token]);
    expect(api.dailyOn, isTrue);
    expect(switchOn(tester), isTrue);
    expect(k('me-daily-time'), findsOneWidget);
    expect(find.text('7:30 AM'), findsOneWidget);
    await tester.tap(k('me-daily-reminder'));
    await tester.pumpAndSettle();
    expect(api.dailyOn, isFalse);
    expect(k('me-daily-time'), findsNothing);
  });

  testWidgets('the time is the one the server has, and choosing a time tells the server', (tester) async {
    final api = FakeApi()
      ..dailyOn = true
      ..dailyTime = '06:45';
    await openMe(tester, api: api, push: FakePush());
    await tester.ensureVisible(k('me-daily-time'));
    await tester.pumpAndSettle(); // the scroll only moves the row out from under the bottom bar on the next frame
    expect(find.text('6:45 AM'), findsOneWidget);
    await tester.tap(k('me-daily-time'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(api.dailyTime, '06:45');
  });

  testWidgets('refusing the permission leaves it off, says why, and tells the server nothing', (tester) async {
    final api = await openMe(tester, push: FakePush(allowed: false));
    await tester.ensureVisible(k('me-daily-reminder'));
    await tester.tap(k('me-daily-reminder'));
    await tester.pumpAndSettle();
    expect(k('daily-denied'), findsOneWidget);
    expect(api.registeredTokens, isEmpty);
    expect(api.dailyOn, isFalse);
    expect(switchOn(tester), isFalse);
  });

  testWidgets('a server failure leaves the switch as it was and says so', (tester) async {
    final api = FakeApi()..alertsFail = true;
    await openMe(tester, api: api, push: FakePush());
    await tester.ensureVisible(k('me-daily-reminder'));
    await tester.tap(k('me-daily-reminder'));
    await tester.pumpAndSettle();
    expect(k('daily-error'), findsOneWidget);
    expect(switchOn(tester), isFalse);
  });

  group('on by default: the phone is asked once', () {
    testWidgets('with the reminder on on the server, landing on Today asks the phone and registers it', (tester) async {
      final push = FakePush();
      final api = FakeApi()
        ..dailyOn = true
        ..profiles.add(me);
      await pumpApp(tester, api: api, overrides: [pushServiceProvider.overrideWithValue(push)]);
      expect(push.asked, 1);
      expect(api.registeredTokens, contains(FakePush.token));
    });

    testWidgets('a no is remembered: nothing is registered, and nothing more is asked', (tester) async {
      final push = FakePush(allowed: false);
      final api = FakeApi()
        ..dailyOn = true
        ..profiles.add(me);
      await pumpApp(tester, api: api, overrides: [pushServiceProvider.overrideWithValue(push)]);
      expect(push.asked, 1);
      expect(api.registeredTokens, isEmpty);
    });

    testWidgets('with every kind off on the server, the phone is not asked at all', (tester) async {
      final push = FakePush();
      final api = FakeApi()..profiles.add(me); // dailyOn and transitOn are false
      await pumpApp(tester, api: api, overrides: [pushServiceProvider.overrideWithValue(push)]);
      expect(push.asked, 0);
    });
  });
}
