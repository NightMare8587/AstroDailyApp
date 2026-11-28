import 'package:astrodaily/core/api/calendar.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/features/calendar/calendar_page.dart';
import 'package:astrodaily/core/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const me = BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', birthTime: '07:45', placeName: 'Pune, Maharashtra', moonSign: 4);
Finder k(String key) => find.byKey(ValueKey(key));

Future<FakeApi> openCalendar(WidgetTester tester, {FakeApi? api, Map<String, Object> prefs = const {}}) async {
  final a = api ?? FakeApi();
  a.profiles.add(me);
  await pumpApp(tester, api: a, prefs: prefs);
  await tester.tap(k('open-calendar'));
  await tester.pumpAndSettle();
  return a;
}

BoxDecoration ring(WidgetTester tester, String key) {
  final box = tester.widget<Container>(find.descendant(of: k(key), matching: find.byType(Container)).first);
  return box.decoration! as BoxDecoration;
}

void main() {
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

  testWidgets('good, go-easy, full-moon and new-moon days get their own ring; today is filled', (tester) async {
    await openCalendar(tester);
    expect(ring(tester, 'cal-day-3').border!.top.color, Night.teal);
    expect(ring(tester, 'cal-day-4').border!.top.color, Night.rose);
    expect(ring(tester, 'cal-day-10').border!.top.color, Night.gold);
    expect(ring(tester, 'cal-day-20').border!.top.color, Night.cyan);
    expect(ring(tester, 'cal-day-5').border, isNull);
    final today = DateTime.now().day;
    expect(ring(tester, 'cal-day-$today').color, isNotNull); // filled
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
    final api = await openCalendar(tester);
    await tester.tap(k('cal-day-11'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: k('day-tags'), matching: find.text('Panchami · Krishna paksha')), findsOneWidget);
    expect(find.descendant(of: k('day-tags'), matching: find.text('Ekadashi')), findsOneWidget);
    final asked = api.lastPersonalCall!.date!;
    final now = DateTime.now();
    expect([asked.year, asked.month, asked.day], [now.year, now.month, 11]);
    expect(find.text('SUITS TODAY'), findsOneWidget); // the day's card
    expect(k('daily-text'), findsNothing); // the written paragraph is only for today and tomorrow
  });

  testWidgets('a festival day has a dot, appears in the month list, and shows its name on the day page', (tester) async {
    await openCalendar(tester);
    expect(k('cal-fest-14'), findsOneWidget);
    expect(k('cal-fest-13'), findsNothing);
    expect(find.descendant(of: k('cal-festivals'), matching: find.text('Diwali (Lakshmi Puja)')), findsOneWidget);
    await tester.tap(k('cal-fest-row-14'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: k('day-tags'), matching: find.text('Diwali (Lakshmi Puja)')), findsOneWidget);
  });

  testWidgets('a day without a festival shows no festival tag', (tester) async {
    await openCalendar(tester);
    await tester.tap(k('cal-day-5'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: k('day-tags'), matching: find.text('Diwali (Lakshmi Puja)')), findsNothing);
  });

  testWidgets('a full moon day says so once and shows its tithi', (tester) async {
    await openCalendar(tester);
    await tester.tap(k('cal-day-10'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: k('day-tags'), matching: find.text('Purnima · Shukla paksha')), findsOneWidget);
    expect(find.descendant(of: k('day-tags'), matching: find.text('Full moon')), findsOneWidget);
    expect(find.descendant(of: k('day-tags'), matching: find.text('Purnima')), findsNothing); // not repeated as a special day
  });

  testWidgets('in Hindi the labels and the tithi are in Hindi', (tester) async {
    await openCalendar(tester, prefs: {'lang': 'hi'});
    expect(find.text('कैलेंडर'), findsWidgets);
    expect(find.text('अच्छा दिन'), findsOneWidget);
    await tester.tap(k('cal-day-20'));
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
