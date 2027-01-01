import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/api/muhurta.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'helpers.dart';

const me = BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', birthTime: '07:45', placeName: 'Pune, Maharashtra', moonSign: 4);
Finder k(String key) => find.byKey(ValueKey(key));

Future<FakeApi> openMuhurta(WidgetTester tester, {FakeApi? api, Map<String, Object> prefs = const {}}) async {
  final a = api ?? FakeApi();
  a.profiles.add(me);
  await pumpApp(tester, api: a, prefs: prefs);
  tester.view.physicalSize = const Size(1080, 4800); // the calendar is longer than one screen, and a list builds only what is in view
  addTearDown(tester.view.resetPhysicalSize);
  await tester.tap(k('open-calendar'));
  await tester.pumpAndSettle();
  await tester.tap(k('open-muhurta'));
  await tester.pumpAndSettle();
  return a;
}

/// A place far north on a day without a sunrise.
class _NoSunrise extends _EmptyLists {
  @override
  String? get sunrise => null;
}

/// A day with nothing in its lists.
class _EmptyLists extends FakeApi {
  String? get sunrise => '2026-12-04T06:58:00+05:30';

  @override
  Future<MuhurtaDetail> muhurtaDay(String task, DateTime date, {int? placeId, String? direction}) async => MuhurtaDetail.fromJson({
        'date': DateFormat('yyyy-MM-dd').format(date),
        'sunrise': sunrise,
        'sunset': sunrise,
        'tithi': {'en': 'Dashami', 'hi': 'दशमी'},
        'paksha': 'shukla',
        'nakshatra': {'en': 'Hasta', 'hi': 'हस्त'},
        'choghadiya': [],
        'spans': [],
        'muhurtas': [],
        'task': {'date': DateFormat('yyyy-MM-dd').format(date), 'rating': 'okay', 'windows': [], 'avoid': []},
      });
}

DateTime today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

void main() {
  test('a day in full is read from the server answer', () {
    final d = MuhurtaDetail.fromJson({
      'date': '2026-12-04',
      'timezone': 'Asia/Kolkata',
      'sunrise': '2026-12-04T06:58:00+05:30',
      'sunset': '2026-12-04T17:24:00+05:30',
      'tithi': {'en': 'Ekadashi', 'hi': 'एकादशी'},
      'paksha': 'krishna',
      'nakshatra': {'en': 'Hasta', 'hi': 'हस्त'},
      'choghadiya': [
        {'name': {'en': 'Amrit', 'hi': 'अमृत'}, 'start': '2026-12-04T09:34:00+05:30', 'end': '2026-12-04T10:52:00+05:30', 'nature': 'good', 'meaning': {'en': 'Best time', 'hi': 'सर्वोत्तम'}, 'night': false},
        {'name': {'en': 'Rog', 'hi': 'रोग'}, 'start': '2026-12-04T10:52:00+05:30', 'end': '2026-12-04T12:10:00+05:30', 'nature': 'bad', 'meaning': {'en': 'Avoid', 'hi': 'टालें'}, 'night': false},
      ],
      'spans': [
        {'key': 'rahu_kaal', 'name': {'en': 'Rahu Kaal', 'hi': 'राहु काल'}, 'start': '2026-12-04T10:53:00+05:30', 'end': '2026-12-04T12:08:00+05:30'}
      ],
      'muhurtas': [
        {'number': 1, 'name': {'en': 'Rudra', 'hi': 'रुद्र'}, 'start': '2026-12-04T06:58:00+05:30', 'end': '2026-12-04T07:40:00+05:30', 'nature': 'bad'}
      ],
      'task': {'date': '2026-12-04', 'rating': 'best', 'windows': [], 'avoid': []},
    });
    expect(d.choghadiya.first.range, '09:34–10:52'); // the place's clock, not the phone's
    expect(d.choghadiya.first.covers(DateTime.parse('2026-12-04T05:00:00Z')), isTrue); // 10:30 in India
    expect(d.slotAt(DateTime.parse('2026-12-04T05:00:00Z'))!.name.en, 'Amrit');
    expect(d.slotAfter(d.choghadiya.first)!.name.en, 'Rog');
    expect(d.slotAt(DateTime.parse('2026-12-04T20:00:00Z')), isNull);
    expect(d.spans.single.range, '10:53–12:08');
    expect(d.muhurtas.single.good, isFalse);
    expect((d.sunrise, d.sunset), ('06:58', '17:24'));
  });

  test('a day without a sunrise is read, with nothing in its lists', () {
    final d = MuhurtaDetail.fromJson({
      'date': '2026-12-21',
      'sunrise': null,
      'sunset': null,
      'tithi': {'en': 'Ekadashi', 'hi': 'एकादशी'},
      'paksha': 'krishna',
      'nakshatra': {'en': 'Hasta', 'hi': 'हस्त'},
      'choghadiya': [],
      'spans': [],
      'muhurtas': [],
      'task': {'date': '2026-12-21', 'rating': 'okay', 'windows': [], 'avoid': []},
    });
    expect((d.sunrise, d.sunset), (null, null));
    expect(d.slotAt(DateTime.now()), isNull);
  });

  for (final (lang, line) in [('en', 'There is no sunrise here on this day, so there are no good times to show.'), ('hi', 'इस दिन यहाँ सूर्योदय नहीं होता, इसलिए दिखाने के लिए कोई अच्छा समय नहीं है।')]) {
    testWidgets('a day without a sunrise shows one line and none of the empty sections: $lang', (tester) async {
      await openMuhurta(tester, api: _NoSunrise(), prefs: {'lang': lang});
      expect(tester.takeException(), isNull);
      expect(k('muhurta-error'), findsNothing);
      expect(find.text(line), findsOneWidget);
      expect(k('mu-date'), findsOneWidget); // the tithi and the date stay
      for (final key in ['mu-best', 'mu-now', 'mu-timeline', 'mu-special', 'mu-fifteen']) {
        expect(k(key), findsNothing);
      }
    });
  }

  testWidgets('a day with a sunrise but empty lists keeps the verdict and leaves out the empty sections', (tester) async {
    await openMuhurta(tester, api: _EmptyLists());
    expect(tester.takeException(), isNull);
    expect(k('mu-best'), findsOneWidget);
    for (final key in ['mu-no-sunrise', 'mu-now', 'mu-timeline', 'mu-special', 'mu-fifteen']) {
      expect(k(key), findsNothing);
    }
  });

  testWidgets('Calendar opens Muhurta: task chips, today in the date card, the choghadiya now, the best windows, the day and the 15 muhurtas', (tester) async {
    final api = await openMuhurta(tester);
    for (final t in ['Journey', 'Job or business', 'Vehicle', 'Housewarming', 'Property']) {
      expect(find.text(t), findsOneWidget);
    }
    expect(api.muhurtaDayCalls.single, ('travel', today()));
    expect(find.text(DateFormat('EEE, d MMM y').format(today())), findsOneWidget);
    expect(find.text('Dashami · Shukla paksha'), findsOneWidget);
    // the slot running now, its state and what follows
    expect(find.text('CHOGHADIYA NOW'), findsOneWidget);
    expect(find.descendant(of: k('mu-now'), matching: find.text('Shubh')), findsOneWidget);
    expect(find.descendant(of: k('mu-now'), matching: find.text('Auspicious')), findsOneWidget);
    expect(k('mu-now-left'), findsOneWidget);
    expect(find.descendant(of: k('mu-next-slot'), matching: find.textContaining('Rog')), findsOneWidget);
    // the task verdict with its reasons
    await tester.scrollUntilVisible(k('mu-best'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('Best time for this: Journey'), findsOneWidget);
    expect(find.text('09:30–10:45'), findsOneWidget);
    expect(find.text('· Thursday is a favourable day'), findsOneWidget);
    // the day's choghadiya, special times and the 15 muhurtas
    await tester.scrollUntilVisible(k('mu-timeline'), 400, scrollable: find.byType(Scrollable).first);
    expect(find.text('CHOGHADIYA THROUGH THE DAY'.replaceAll('CHOGHADIYA THROUGH THE DAY', 'Choghadiya through the day')), findsOneWidget);
    await tester.scrollUntilVisible(k('mu-special'), 600, scrollable: find.byType(Scrollable).first);
    expect(find.text('Rahu Kaal'), findsOneWidget);
    expect(find.text('10:53–12:09'), findsOneWidget);
    await tester.scrollUntilVisible(k('mu-fifteen'), 600, scrollable: find.byType(Scrollable).first);
    expect(find.text('6 of 15 · day'), findsOneWidget);
    expect(find.text('Vishvedeva'), findsOneWidget);
  });

  testWidgets('the date strip shows seven days with a dot for each rating, and picking a day loads it', (tester) async {
    final api = await openMuhurta(tester);
    final t = today();
    for (var i = -3; i <= 3; i++) {
      final d = DateTime(t.year, t.month, t.day + i);
      expect(k('mu-strip-${d.month}-${d.day}'), findsOneWidget);
    }
    final dot = tester.widget<Container>(k('mu-dot-${t.month}-${t.day}'));
    expect(((dot.decoration! as BoxDecoration).color), isNot(Colors.transparent)); // today has a rating
    final other = DateTime(t.year, t.month, t.day + 2);
    await tester.tap(k('mu-strip-${other.month}-${other.day}'));
    await tester.pumpAndSettle();
    expect(api.muhurtaDayCalls.last, ('travel', other));
    expect(find.text(DateFormat('EEE, d MMM y').format(other)), findsOneWidget);
    expect(k('mu-now'), findsNothing); // "now" is only for today
    expect(k('mu-best'), findsOneWidget);
  });

  testWidgets('the arrows step one day at a time', (tester) async {
    final api = await openMuhurta(tester);
    final t = today();
    await tester.tap(k('mu-next'));
    await tester.pumpAndSettle();
    expect(api.muhurtaDayCalls.last.$2, DateTime(t.year, t.month, t.day + 1));
    await tester.tap(k('mu-prev'));
    await tester.pumpAndSettle();
    await tester.tap(k('mu-prev'));
    await tester.pumpAndSettle();
    expect(api.muhurtaDayCalls.last.$2, DateTime(t.year, t.month, t.day - 1));
  });

  testWidgets('choosing another task asks for it', (tester) async {
    final api = await openMuhurta(tester);
    await tapKey(tester, const ValueKey('task-vehicle'));
    expect(api.muhurtaDayCalls.last, ('vehicle', today()));
    expect(api.muhurtaCalls.any((c) => c.$1 == 'vehicle'), isTrue); // and the month ratings for the dots
  });

  testWidgets('the direction of travel is only for a journey; choosing one is sent, choosing it again clears it', (tester) async {
    final api = await openMuhurta(tester);
    expect(k('muhurta-direction'), findsOneWidget); // travel is the first task
    await tester.tap(k('muhurta-direction'));
    await tester.pumpAndSettle();
    await tester.tap(k('direction-south'));
    await tester.pumpAndSettle();
    expect(api.muhurtaWhere.last, (null, 'south'));
    await tester.tap(k('muhurta-direction'));
    await tester.pumpAndSettle();
    await tester.tap(k('direction-south'));
    await tester.pumpAndSettle();
    expect(api.muhurtaWhere.last, (null, null));
    await tester.tap(k('muhurta-direction'));
    await tester.pumpAndSettle();
    await tester.tap(k('direction-west'));
    await tester.pumpAndSettle();
    await tapKey(tester, const ValueKey('task-vehicle'));
    expect(k('muhurta-direction'), findsNothing);
    expect(api.muhurtaWhere.last, (null, null)); // a direction is not sent for another task
  });

  testWidgets('the place of the event can be chosen, and sent with every request, and changed back to the home city', (tester) async {
    final api = await openMuhurta(tester);
    expect(find.text('Home city'), findsOneWidget);
    await tester.tap(k('muhurta-place'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('city-search')), 'pune');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Pune').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Pune'), findsWidgets);
    expect(api.muhurtaWhere.last.$1, pune.id);
    expect(api.muhurtaWhere.where((w) => w.$1 == pune.id).length, greaterThan(1)); // the day and the month dots
    await tester.tap(k('muhurta-place'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use my home city'));
    await tester.pumpAndSettle();
    expect(find.text('Home city'), findsOneWidget);
    expect(api.muhurtaWhere.last.$1, isNull);
  });

  testWidgets('the month view picks any day of any month', (tester) async {
    final api = await openMuhurta(tester);
    final t = today();
    await tester.tap(k('mu-month'));
    await tester.pumpAndSettle();
    expect(find.text(DateFormat('MMMM y').format(t)), findsOneWidget);
    await tester.tap(k('mu-month-next'));
    await tester.pumpAndSettle();
    final next = DateTime(t.year, t.month + 1);
    expect(find.text(DateFormat('MMMM y').format(next)), findsOneWidget);
    expect(api.muhurtaCalls.length, greaterThanOrEqualTo(2));
    await tester.tap(k('mu-month-day-15'));
    await tester.pumpAndSettle();
    expect(api.muhurtaDayCalls.last, ('travel', DateTime(next.year, next.month, 15)));
    expect(find.text(DateFormat('EEE, d MMM y').format(DateTime(next.year, next.month, 15))), findsOneWidget);
  });

  testWidgets('a free account sees a lock that opens Premium', (tester) async {
    await openMuhurta(tester, api: FakeApi()..muhurtaLocked = true);
    expect(k('muhurta-locked'), findsOneWidget);
    expect(find.text('Muhurta is part of Premium.'), findsOneWidget);
    expect(k('mu-now'), findsNothing);
    expect(find.text('Why?'), findsNothing);
    await tester.tap(k('muhurta-locked'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('paywall-title')), findsOneWidget);
  });

  testWidgets('in Hindi the page, the tasks, the slots and the 15 muhurtas are in Hindi', (tester) async {
    await openMuhurta(tester, prefs: {'lang': 'hi'});
    expect(find.text('यात्रा'), findsOneWidget);
    expect(find.text('अभी का चौघड़िया'.toUpperCase()), findsOneWidget);
    expect(tester.widget<Text>(k('mu-now-name')).data, 'शुभ');
    expect(find.text('शुभ'), findsWidgets);
    final windowWhy = find.descendant(of: k('mu-best'), matching: find.text('क्यों?'));
    expect(windowWhy, findsOneWidget); // the day rating has no day-wide reason
    await tester.ensureVisible(windowWhy);
    await tester.tap(windowWhy);
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    expect(find.descendant(of: sheet, matching: find.text('गुरुवार शुभ दिन है')), findsOneWidget);
    expect(find.text('ध्रुव से पूछें'), findsOneWidget);
    Navigator.of(tester.element(sheet)).pop();
    await tester.pumpAndSettle();
    final nextWhy = find.descendant(of: k('mu-next-slot'), matching: find.text('क्यों?'));
    await tester.ensureVisible(nextWhy);
    await tester.pumpAndSettle();
    await tester.tap(nextWhy);
    await tester.pumpAndSettle();
    expect(find.descendant(of: sheet, matching: find.text('रोग का अर्थ')), findsOneWidget);
    Navigator.of(tester.element(sheet)).pop();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(k('mu-fifteen'), 800, scrollable: find.byType(Scrollable).first);
    expect(find.text('15 में से 6 · दिन'), findsOneWidget);
    expect(find.text('वाराह'), findsOneWidget);
    expect(find.descendant(of: k('mu-fifteen'), matching: find.text('क्यों?')), findsNothing);
  });
}
