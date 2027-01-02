import 'dart:async';

import 'package:astrodaily/core/api/api_client.dart';
import 'package:astrodaily/core/api/calendar.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:astrodaily/core/theme/starry_background.dart';
import 'package:astrodaily/features/calendar/day_page.dart';
import 'package:astrodaily/features/calendar/week_page.dart';
import 'package:astrodaily/features/premium/offer_paywall_page.dart';
import 'package:astrodaily/features/premium/premium_button.dart';
import 'package:astrodaily/features/today/window_clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

Finder k(String key) => find.byKey(ValueKey(key));
Finder within(String key, Finder child) =>
    find.descendant(of: k(key), matching: child);

Future<void> openWeek(
  WidgetTester tester,
  DateTime start, {
  FakeApi? api,
  DateTime? now,
}) async {
  await pumpApp(tester, api: api, prefs: {'rashi': 4}, now: now);
  tester.view.physicalSize = const Size(
    1080,
    3600,
  ); // tall enough that the whole list is built
  addTearDown(tester.view.resetPhysicalSize);
  tester
      .state<NavigatorState>(find.byType(Navigator).first)
      .push(MaterialPageRoute(builder: (_) => WeekPage(start: start)));
  await tester.pumpAndSettle();
}

class _WeekApi extends FakeApi {
  final requestedDays = <DateTime>[];

  @override
  Future<DayCard> myCard({
    required String lang,
    DateTime? date,
    int? placeId,
  }) async {
    if (date != null) {
      requestedDays.add(date);
    }
    return super.myCard(lang: lang, date: date, placeId: placeId);
  }
}

class _PendingWeekApi extends FakeApi {
  final month = Completer<CalendarMonth>();

  @override
  Future<CalendarMonth> calendarMonth(int year, int month) => this.month.future;
}

void main() {
  testWidgets('week loading and calendar errors use the shared star field', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final api = _PendingWeekApi();
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          apiClientProvider.overrideWithValue(api),
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: MaterialApp(home: WeekPage(start: DateTime(2025, 3, 3))),
      ),
    );
    Finder starsBehind(String state) =>
        find.ancestor(of: k(state), matching: find.byType(StarryBackground));
    expect(starsBehind('week-loading'), findsOneWidget);
    api.month.completeError(ApiException('network'));
    await tester.pumpAndSettle();
    expect(starsBehind('week-error'), findsOneWidget);
  });

  testWidgets(
    'premium shows seven numbered bars and rows plus best day and go easy',
    (tester) async {
      final api = _WeekApi();
      await openWeek(tester, DateTime(2025, 3, 1), api: api);
      expect(find.text('Your week ahead'), findsOneWidget);
      expect(find.text('1 Mar – 7 Mar'), findsOneWidget);
      expect(find.text('Score out of 5'), findsOneWidget);
      for (final (i, score) in [3, 3, 4, 2, 3, 3, 3].indexed) {
        expect(
          within('week-bar-${i + 1}', find.text('$score')),
          findsOneWidget,
        );
        expect(
          within('week-day-${i + 1}', k('week-day-score')),
          findsOneWidget,
        );
      }
      expect(within('week-day-3', k('week-best')), findsOneWidget);
      expect(within('week-day-4', k('week-slow')), findsOneWidget);
      expect(k('week-best-card'), findsOneWidget);
      expect(k('week-slow-card'), findsOneWidget);
      expect(k('week-hero'), findsNothing);
      expect(k('week-unlock'), findsNothing);
      expect(api.requestedDays, isEmpty);
      await tapKey(tester, const ValueKey('week-day-6'));
      expect(
        tester.widget<DayPage>(find.byType(DayPage)).day.date,
        DateTime(2025, 3, 6),
      );
    },
  );

  testWidgets('premium omits the two highlights when every score is equal', (
    tester,
  ) async {
    await openWeek(tester, DateTime(2025, 3, 5));
    expect(k('week-glance'), findsOneWidget);
    expect(k('week-best-card'), findsNothing);
    expect(k('week-slow-card'), findsNothing);
  });

  testWidgets('a week that runs into the next month still shows seven days', (
    tester,
  ) async {
    final api = FakeApi();
    await openWeek(tester, DateTime(2025, 3, 29), api: api);
    expect(api.calendarCalls, containsAll(['2025-3', '2025-4']));
    expect(find.text('29 Mar – 4 Apr'), findsOneWidget);
    for (final day in [29, 30, 31, 1, 2, 3, 4]) {
      expect(k('week-day-$day'), findsOneWidget);
    }
  });

  testWidgets(
    'free Sunday has a Tomorrow hero, fixed guidance and six private locked tiles',
    (tester) async {
      final now = DateTime(2025, 3, 2, 18);
      final first = WeekPage.startFor(now);
      final api = _WeekApi()..lockedAfterDay = 3;
      await openWeek(tester, first, api: api, now: now);
      expect(find.text('Tomorrow · Mon 3 Mar'), findsOneWidget);
      expect(within('week-hero', find.text('Good day')), findsOneWidget);
      expect(
        tester.widget<CircularProgressIndicator>(k('week-hero-score')).value,
        .8,
      );
      expect(
        within(
          'week-hero',
          find.text('Make time for something important you want to get done.'),
        ),
        findsOneWidget,
      );
      expect(
        within('week-hero', find.text('See tomorrow in full')),
        findsOneWidget,
      );
      expect(
        within('week-hero', find.textContaining('Panchami')),
        findsNothing,
      );
      expect(api.requestedDays, isEmpty);
      expect(find.text('Which day is your best?'), findsNothing);
      expect(
        find.text('6 more days are scored for your chart'),
        findsNothing,
      );
      expect(k('week-glance'), findsNothing);
      expect(k('week-best-card'), findsNothing);
      for (var day = 4; day <= 9; day++) {
        final row = 'week-day-$day';
        expect(
          within(row, find.byIcon(Icons.lock_outline_rounded)),
          findsOneWidget,
        );
        expect(within(row, k('week-day-score')), findsNothing);
        for (final label in ['Good day', 'Go-easy day', 'Steady day']) {
          expect(within(row, find.text(label)), findsNothing);
        }
      }
      await tapKey(tester, const ValueKey('week-day-4'));
      expect(
        tester.widget<OfferPaywallPage>(find.byType(OfferPaywallPage)).source,
        'week_day',
      );
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      expect(tester.widget(k('week-unlock')), isA<PremiumButton>());
      expect(tester.widget(k('week-full-day')), isA<TextButton>());
      await tapKey(tester, const ValueKey('week-unlock'));
      expect(
        tester.widget<OfferPaywallPage>(find.byType(OfferPaywallPage)).source,
        'week_day',
      );
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('week-full-day'));
      expect(tester.widget<DayPage>(find.byType(DayPage)).day.date, first);
      expect(api.requestedDays, [first]);
    },
  );

  testWidgets('free weekday has a Today hero and an unlocked tomorrow row', (
    tester,
  ) async {
    final now = DateTime(2025, 3, 3, 8);
    final api = _WeekApi()..lockedAfterDay = 4;
    await openWeek(tester, WeekPage.startFor(now), api: api, now: now);
    expect(find.text('Today · Mon 3 Mar'), findsOneWidget);
    expect(find.text('5 more days are scored for your chart'), findsNothing);
    expect(find.text('See today in full'), findsOneWidget);
    expect(within('week-day-4', k('week-day-score')), findsOneWidget);
    expect(within('week-day-4', find.text('2')), findsOneWidget);
    expect(
      within('week-day-4', find.byIcon(Icons.lock_outline_rounded)),
      findsNothing,
    );
    expect(api.requestedDays, isEmpty);
    await tapKey(tester, const ValueKey('week-day-4'));
    expect(
      tester.widget<DayPage>(find.byType(DayPage)).day.date,
      DateTime(2025, 3, 4),
    );
  });

  testWidgets(
    'free week places the unlock above the fold with special dates in one caption',
    (tester) async {
      tester.view.physicalSize = const Size(393, 873);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final api = _WeekApi()..lockedAfterDay = 9;
      final now = DateTime(2025, 3, 8);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(api),
            sharedPreferencesProvider.overrideWithValue(prefs),
            nowProvider.overrideWithValue(() => now),
          ],
          child: MaterialApp(home: WeekPage(start: now)),
        ),
      );
      await tester.pumpAndSettle();

      expect(k('week-unlock').hitTestable(), findsOneWidget);
      expect(
        tester.getBottomLeft(k('week-unlock')).dy,
        lessThan(tester.getTopLeft(k('ask-bar')).dy),
      );
      expect(tester.getTopLeft(k('sky')).dy, 0);
      expect(
        tester.getTopLeft(k('week-hero')).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(find.byType(AppBar)).dy),
      );
      expect(
        within(
          'week-hero',
          find.text(
            'Stick with your usual plans and take things one step at a time.',
          ),
        ),
        findsOneWidget,
      );
      for (final day in [10, 11, 14]) {
        expect(within('week-day-$day', k('week-day-score')), findsNothing);
      }
      expect(within('week-day-10', find.textContaining('Full moon')), findsOneWidget);
      expect(within('week-day-11', find.textContaining('Ekadashi')), findsOneWidget);
      expect(within('week-day-14', find.textContaining('Diwali')), findsOneWidget);
      expect(api.requestedDays, isEmpty);
    },
  );

  testWidgets('a low score uses the Go easy verdict and one plain sentence', (
    tester,
  ) async {
    final now = DateTime(2025, 3, 4);
    await openWeek(tester, now, api: _WeekApi()..lockedAfterDay = 5, now: now);
    expect(within('week-hero', find.text('Go easy')), findsOneWidget);
    expect(
      within(
        'week-hero',
        find.text(
          'Keep the day light by finishing what you started and leaving new plans for later.',
        ),
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<CircularProgressIndicator>(k('week-hero-score')).value,
      .4,
    );
  });

  for (final locked in [true, false]) {
    testWidgets(
      '${locked ? 'free' : 'premium'} week fits 320 px at 200% Hindi text',
      (tester) async {
        tester.view.physicalSize = const Size(320, 565);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        SharedPreferences.setMockInitialValues({'lang': 'hi'});
        final prefs = await SharedPreferences.getInstance();
        final api = _WeekApi()..lockedAfterDay = locked ? 4 : null;
        final now = DateTime(2025, 3, 3);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              apiClientProvider.overrideWithValue(api),
              sharedPreferencesProvider.overrideWithValue(prefs),
              nowProvider.overrideWithValue(() => now),
            ],
            child: MaterialApp(home: WeekPage(start: now)),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(StarryBackground), findsOneWidget);
        expect(
          tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
          Colors.transparent,
        );
        expect(find.text('आपका आने वाला हफ़्ता'), findsOneWidget);
        if (locked) {
          await tester.scrollUntilVisible(
            k('week-remaining-days'),
            180,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          await tester.ensureVisible(k('week-day-9'));
          await tester.pumpAndSettle();
          expect(k('week-day-9').hitTestable(), findsOneWidget);
        }
        await tester.scrollUntilVisible(
          k(locked ? 'week-unlock' : 'week-day-9'),
          240,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }

  test(
    'from the Sunday message the week starts tomorrow, any other day today',
    () {
      expect(
        WeekPage.startFor(DateTime(2025, 3, 2, 18, 5)),
        DateTime(2025, 3, 3),
      );
      expect(
        WeekPage.startFor(DateTime(2025, 3, 5, 9, 0)),
        DateTime(2025, 3, 5),
      );
    },
  );

  testWidgets('the push action "week" opens it over the Today tab', (
    tester,
  ) async {
    final push = FakePush();
    await pumpApp(
      tester,
      prefs: {'rashi': 4},
      overrides: [pushServiceProvider.overrideWithValue(push)],
    );
    push.tap('week');
    await tester.pumpAndSettle();
    expect(find.byType(WeekPage), findsOneWidget);
  });

  testWidgets('Ask Dhruv carries the open days, best day and slowest', (
    tester,
  ) async {
    final api = FakeApi()..lockedAfterDay = 4;
    await openWeek(
      tester,
      DateTime(2025, 3, 3),
      api: api,
      now: DateTime(2025, 3, 3),
    );
    await tester.tap(k('ask-bar'));
    await tester.pumpAndSettle();
    expect(
      find.text('Which day is best for something important?'),
      findsOneWidget,
    );
    final topic = await sendTopicStarter(tester, api);
    expect(topic.source, 'week');
    expect(topic.note, 'Mon 3 Mar 4, Tue 4 Mar 2, best Mon, slowest Tue');
  });

  testWidgets('text weights keep w800 only for verdict on free Week and none elsewhere on premium', (tester) async {
    List<String> textsAtWeight(FontWeight w) => [
      for (final t in tester.widgetList<Text>(find.byType(Text)))
        if (t.style?.fontWeight == w) t.data ?? t.textSpan?.toPlainText() ?? '',
    ];

    final freeApi = FakeApi()..lockedAfterDay = 4;
    await openWeek(tester, DateTime(2025, 3, 3), api: freeApi, now: DateTime(2025, 3, 3));
    expect(textsAtWeight(FontWeight.w800), ['Good day', 'See your score for the days ahead']);
    expect(textsAtWeight(FontWeight.w700), isEmpty);

    await openWeek(tester, DateTime(2025, 3, 1), now: DateTime(2025, 3, 1));
    expect(textsAtWeight(FontWeight.w800), isEmpty);
    expect(textsAtWeight(FontWeight.w700), isEmpty);
  });
}
