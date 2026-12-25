import 'package:astrodaily/features/calendar/week_page.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

Finder k(String key) => find.byKey(ValueKey(key));

Future<void> openWeek(WidgetTester tester, DateTime start, {FakeApi? api, FakePush? push}) async {
  await pumpApp(tester, api: api, prefs: {'rashi': 4}, overrides: [if (push != null) pushServiceProvider.overrideWithValue(push)]);
  tester.view.physicalSize = const Size(1080, 3600); // tall enough that the whole list is built
  addTearDown(tester.view.resetPhysicalSize);
  tester.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute(builder: (_) => WeekPage(start: start)));
  await tester.pumpAndSettle();
}

void main() {
  askAboutWeek();
  testWidgets('seven days, the best day and the day to go slowly marked', (tester) async {
    await openWeek(tester, DateTime(2025, 3, 1));
    expect(find.text('Your week ahead'), findsOneWidget);
    for (var d = 1; d <= 7; d++) {
      expect(k('week-day-$d'), findsOneWidget);
    }
    expect(k('week-best'), findsOneWidget);
    expect(k('week-slow'), findsOneWidget);
    // day 3 scores 4 and day 4 scores 2 in the fake calendar
    expect(find.descendant(of: k('week-day-3'), matching: k('week-best')), findsOneWidget);
    expect(find.descendant(of: k('week-day-4'), matching: k('week-slow')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a week that runs into the next month still shows seven days', (tester) async {
    final api = FakeApi();
    await openWeek(tester, DateTime(2025, 3, 29), api: api);
    expect(api.calendarCalls, containsAll(['2025-3', '2025-4']));
    for (final d in [29, 30, 31, 1, 2, 3, 4]) {
      expect(k('week-day-$d'), findsOneWidget);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('days a free account cannot open show a lock and are never marked best', (tester) async {
    final api = FakeApi()..lockedAfterDay = 4;
    await openWeek(tester, DateTime(2025, 3, 1), api: api);
    expect(find.byIcon(Icons.lock_outline_rounded), findsNWidgets(3));
    expect(find.descendant(of: k('week-day-6'), matching: find.byType(Container)), findsWidgets);
    expect(find.descendant(of: k('week-day-5'), matching: k('week-best')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  test('from the Sunday message the week starts tomorrow, any other day today', () {
    expect(WeekPage.startFor(DateTime(2025, 3, 2, 18, 5)), DateTime(2025, 3, 3)); // a Sunday
    expect(WeekPage.startFor(DateTime(2025, 3, 5, 9, 0)), DateTime(2025, 3, 5));
  });

  testWidgets('the push action "week" opens it over the Today tab', (tester) async {
    final push = FakePush();
    await pumpApp(tester, prefs: {'rashi': 4}, overrides: [pushServiceProvider.overrideWithValue(push)]);
    push.tap('week');
    await tester.pumpAndSettle();
    expect(find.byType(WeekPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}

void askAboutWeek() {
  testWidgets('"Ask about this" on the week opens a chat that carries the days, the best day and the slowest', (tester) async {
    final api = FakeApi();
    await openWeek(tester, DateTime(2025, 3, 1), api: api);
    await tester.tap(k('ask-bar')); // the pinned bar replaced the button
    await tester.pumpAndSettle();
    expect(find.text('Which day is best for something important?'), findsOneWidget);
    final t = await sendTopicStarter(tester, api);
    expect(t.source, 'week');
    expect(t.note, allOf(contains('best Mon'), contains('slowest')));
    await tester.pumpWidget(const SizedBox());
  });
}
