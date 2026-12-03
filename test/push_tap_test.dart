import 'package:astrodaily/core/state/providers.dart';
import 'package:flutter/material.dart';
import 'package:astrodaily/features/calendar/calendar_page.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  testWidgets('tapping a notification opens the screen it names', (tester) async {
    final push = FakePush();
    await pumpApp(tester, prefs: {'rashi': 4}, overrides: [pushServiceProvider.overrideWithValue(push)]);
    expect(find.text('Sounds'), findsWidgets);
    push.tapped.add('sounds');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('scene-sleep')), findsOneWidget); // the Sounds tab is showing
    expect(analyticsLog.events, contains('push_open {action: sounds}'));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('premium opens the paywall, and an unknown name does nothing', (tester) async {
    final push = FakePush();
    await pumpApp(tester, prefs: {'rashi': 4}, overrides: [pushServiceProvider.overrideWithValue(push)]);
    push.tapped.add('nowhere');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('paywall-close')), findsNothing);
    push.tapped.add('premium');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('paywall-close')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('sky opens the Sky page, and a planet opens that planet\'s card, over the Today tab', (tester) async {
    final push = FakePush();
    await pumpApp(tester, prefs: {'rashi': 4}, overrides: [pushServiceProvider.overrideWithValue(push)]);
    push.tapped.add('sky');
    await tester.pumpAndSettle();
    expect(find.text('The sky ahead'), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(find.text('The sky ahead'), findsNothing);
    push.tapped.add('planet:relationships');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('planet-pages')), findsOneWidget);
    expect(analyticsLog.events, contains('push_open {action: planet:relationships}'));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('calendar opens the Calendar over the Today tab', (tester) async {
    final push = FakePush();
    await pumpApp(tester, prefs: {'rashi': 4}, overrides: [pushServiceProvider.overrideWithValue(push)]);
    push.tapped.add('calendar');
    await tester.pumpAndSettle();
    expect(find.byType(CalendarPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
