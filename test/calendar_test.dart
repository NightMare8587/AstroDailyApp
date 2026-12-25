import 'package:astrodaily/core/api/calendar.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/features/calendar/calendar_page.dart';
import 'package:astrodaily/core/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const me = BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', birthTime: '07:45', placeName: 'Pune, Maharashtra', moonSign: 4);
Finder k(String key) => find.byKey(ValueKey(key));

Future<FakeApi> openCalendar(WidgetTester tester, {FakeApi? api, Map<String, Object> prefs = const {}, bool lastMonth = false}) async {
  final a = api ?? FakeApi();
  a.profiles.add(me);
  await pumpApp(tester, api: a, prefs: prefs);
  tester.view.physicalSize = const Size(1080, 4800); // the calendar is longer than one screen, and a list builds only what is in view
  addTearDown(tester.view.resetPhysicalSize);
  await tester.tap(k('open-calendar'));
  await tester.pumpAndSettle();
  if (lastMonth) {
    await tester.tap(k('cal-prev')); // every day of last month is past, so it opens on its own page, never on Today
    await tester.pumpAndSettle();
  }
  return a;
}

/// The colour of the small dot under a day.
Color? dot(WidgetTester tester, String key) {
  final c = tester.widget<Container>(find.descendant(of: k(key), matching: find.byWidgetPredicate((w) => w is Container && w.constraints?.maxWidth == 6 && w.decoration is BoxDecoration)));
  return (c.decoration! as BoxDecoration).color;
}

void main() {
  newLayout();
  test('a month is read from the server answer', () {
    final m = CalendarMonth.fromJson({
      'month': '2026-12',
      'days': [
        {'date': '2026-12-01', 'score': 4, 'tithi': 15, 'tithi_name': {'en': 'Purnima', 'hi': 'पूर्णिमा'}, 'paksha': 'shukla', 'moon': 'full', 'special': 'special_purnima'},
        {'date': '2026-12-02', 'score': 2, 'tithi': 16, 'tithi_name': {'en': 'Pratipada', 'hi': 'प्रतिपदा'}, 'paksha': 'krishna', 'moon': null, 'special': null,
          'festivals': [{'en': 'Diwali (Lakshmi Puja)', 'hi': 'दिवाली (लक्ष्मी पूजा)'}]},
      ],
    });
    expect((m.year, m.month), (2026, 12));
    expect(m.day(1)!.moon, 'full');
    expect(m.day(1)!.isGood, isTrue);
    expect(m.day(2)!.isEasy, isTrue);
    expect(m.day(3), isNull);
    expect(m.day(1)!.festivals, isEmpty); // an answer without the field still reads
    expect(m.day(2)!.festivals.single.of('hi'), 'दिवाली (लक्ष्मी पूजा)');
    expect(ringFor(m.day(1)!), Night.gold); // a full moon outranks a good day
    expect(ringFor(m.day(2)!), Night.rose);
  });

  testWidgets('the Today tab has a calendar button that opens this month', (tester) async {
    final api = await openCalendar(tester);
    final now = DateTime.now();
    expect(api.calendarCalls, ['${now.year}-${now.month}']);
    expect(k('cal-month'), findsOneWidget);
    expect(k('cal-legend'), findsOneWidget);
    for (final t in ['Good day', 'Go-easy day', 'Full moon', 'New moon']) {
      expect(find.text(t), findsOneWidget);
    }
  });

  testWidgets('good, go-easy, full-moon and new-moon days get their own dot; today is filled', (tester) async {
    await openCalendar(tester);
    expect(dot(tester, 'cal-day-3'), Night.teal);
    expect(dot(tester, 'cal-day-4'), Night.rose);
    expect(dot(tester, 'cal-day-10'), Night.gold);
    expect(dot(tester, 'cal-day-20'), Night.cyan);
    expect(dot(tester, 'cal-day-5'), Night.muted.withValues(alpha: .6)); // an ordinary day
    final today = DateTime.now().day;
    final box = tester.widget<Container>(find.descendant(of: k('cal-day-$today'), matching: find.byType(Container)).first);
    expect((box.decoration! as BoxDecoration).color, Night.surfaceRaised); // today is filled
  });

  testWidgets('next and previous month ask for that month', (tester) async {
    final api = await openCalendar(tester);
    await tester.tap(k('cal-next'));
    await tester.pumpAndSettle();
    final now = DateTime.now();
    final next = DateTime(now.year, now.month + 1);
    expect(api.calendarCalls.last, '${next.year}-${next.month}');
    await tester.tap(k('cal-prev'));
    await tester.tap(k('cal-prev'));
    await tester.pumpAndSettle();
    final prev = DateTime(now.year, now.month - 1);
    expect(api.calendarCalls.last, '${prev.year}-${prev.month}');
  });

  testWidgets('a day opens its tithi, the special day, and the same card as Today for that date', (tester) async {
    final api = await openCalendar(tester, lastMonth: true);
    await tester.tap(k('cal-day-11'));
    await tester.pumpAndSettle();
    await tester.tap(k('cal-open-day'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: k('day-tags'), matching: find.text('Panchami · Krishna paksha')), findsOneWidget);
    expect(find.descendant(of: k('day-tags'), matching: find.text('Ekadashi')), findsOneWidget);
    final asked = api.lastPersonalCall!.date!;
    final last = DateTime(DateTime.now().year, DateTime.now().month - 1);
    expect([asked.year, asked.month, asked.day], [last.year, last.month, 11]);
    expect(find.text('SUITS TODAY'), findsOneWidget); // the day's card
    expect(k('daily-text'), findsNothing); // the written paragraph is only for today and tomorrow
    final why = find.text('Why?');
    expect(why, findsNWidgets(2));
    await tester.tap(why.last);
    await tester.pumpAndSettle();
    expect(find.text(fixtureCard().rahuKaal!.reason!), findsOneWidget);
    await tester.tap(find.text('Ask the guide'));
    await tester.pumpAndSettle();
    final topic = await sendTopicStarter(tester, api);
    expect(topic.source, 'calendar');
    expect(topic.label, contains(fixtureCard().rahuKaal!.range));
  });

  testWidgets('a festival day has a dot, appears in the month list, and shows its name on the day page', (tester) async {
    await openCalendar(tester, lastMonth: true);
    expect(k('cal-fest-14'), findsOneWidget);
    expect(k('cal-fest-13'), findsNothing);
    expect(find.descendant(of: k('cal-festivals'), matching: find.text('Diwali (Lakshmi Puja)')), findsOneWidget);
    await tester.tap(k('cal-fest-row-14'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: k('cal-selected'), matching: find.text('Diwali (Lakshmi Puja)')), findsOneWidget); // the row selects the day
    await tester.tap(k('cal-open-day'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: k('day-tags'), matching: find.text('Diwali (Lakshmi Puja)')), findsOneWidget);
  });

  testWidgets('a day without a festival shows no festival tag', (tester) async {
    await openCalendar(tester, lastMonth: true);
    await tester.tap(k('cal-day-5'));
    await tester.pumpAndSettle();
    await tester.tap(k('cal-open-day'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: k('day-tags'), matching: find.text('Diwali (Lakshmi Puja)')), findsNothing);
  });

  testWidgets('a full moon day says so once and shows its tithi', (tester) async {
    await openCalendar(tester, lastMonth: true);
    await tester.tap(k('cal-day-10'));
    await tester.pumpAndSettle();
    await tester.tap(k('cal-open-day'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: k('day-tags'), matching: find.text('Purnima · Shukla paksha')), findsOneWidget);
    expect(find.descendant(of: k('day-tags'), matching: find.text('Full moon')), findsOneWidget);
    expect(find.descendant(of: k('day-tags'), matching: find.text('Purnima')), findsNothing); // not repeated as a special day
  });

  testWidgets('in Hindi the labels and the tithi are in Hindi', (tester) async {
    await openCalendar(tester, prefs: {'lang': 'hi'}, lastMonth: true);
    expect(find.text('कैलेंडर'), findsWidgets);
    expect(find.text('अच्छा दिन'), findsOneWidget);
    await tester.tap(k('cal-day-20'));
    await tester.pumpAndSettle();
    await tester.tap(k('cal-open-day'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: k('day-tags'), matching: find.text('अमावस्या')), findsOneWidget);
  });

  testWidgets('a failed month says so and Retry asks again', (tester) async {
    final api = FakeApi()..calendarFails = true;
    await openCalendar(tester, api: api);
    expect(k('cal-error'), findsOneWidget);
    api.calendarFails = false;
    await tester.tap(k('cal-retry'));
    await tester.pumpAndSettle();
    expect(k('cal-error'), findsNothing);
    expect(k('cal-day-3'), findsOneWidget);
  });

  testWidgets('someone with only a Moon sign (no chart) has no calendar button', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4});
    expect(k('open-calendar'), findsNothing);
  });
}

void newLayout() {
  testWidgets("the whole month shows at once, with the selected day's card under it", (tester) async {
    await openCalendar(tester);
    expect(k('cal-month-grid'), findsOneWidget);
    expect(k('cal-selected'), findsOneWidget);
    expect(k('cal-day-1'), findsOneWidget);
    expect(k('cal-day-28'), findsOneWidget);
    expect(k('cal-week'), findsNothing); // no one-week view and no handle any more
    expect(k('cal-toggle'), findsNothing);
  });

  testWidgets('swiping sideways turns the month', (tester) async {
    await openCalendar(tester);
    final month = tester.widget<Text>(k('cal-month')).data!;
    await tester.fling(k('cal-card'), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(k('cal-month')).data, isNot(month));
  });

  testWidgets('tapping a day changes the card, and the card opens the day', (tester) async {
    await openCalendar(tester, lastMonth: true);
    await tester.tap(k('cal-day-11'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: k('cal-selected'), matching: find.textContaining(' 11')), findsWidgets);
    expect(k('day-tags'), findsNothing); // not opened yet
    await tester.tap(k('cal-open-day'));
    await tester.pumpAndSettle();
    expect(k('day-tags'), findsOneWidget);
  });

  testWidgets('a day in the next five days opens on Today, not on a page of its own', (tester) async {
    final api = await openCalendar(tester);
    final target = DateTime.now().add(const Duration(days: 3));
    if (target.month != DateTime.now().month) {
      await tester.tap(k('cal-next'));
      await tester.pumpAndSettle();
    }
    await tester.tap(k('cal-day-${target.day}'));
    await tester.pumpAndSettle();
    await tester.tap(k('cal-open-day'));
    await tester.pumpAndSettle();
    expect(k('cal-month-grid'), findsNothing); // back on Today
    expect(k('day-tags'), findsNothing); // no day page was opened
    expect(k('today-headline'), findsOneWidget);
    expect(api.lastPersonalCall!.date!.day, target.day); // and it asked for that day
  });

  testWidgets('the Muhurta, date check and week entries are on the calendar', (tester) async {
    await openCalendar(tester);
    expect(k('open-muhurta'), findsOneWidget);
    expect(k('open-datecheck'), findsOneWidget);
    expect(k('open-week'), findsOneWidget);
  });
}
