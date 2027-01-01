import 'dart:io';

import 'package:astrodaily/core/api/muhurta.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/theme/tokens.dart';
import 'package:astrodaily/features/calendar/slot_verdict.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'helpers.dart';
import 'muhurta_test.dart' show k, openMuhurta, today;
import 'screens_test.dart' show loadFonts;

const _cycle = [
  ('Udveg', 'उद्वेग', 'bad'), ('Char', 'चर', 'neutral'), ('Labh', 'लाभ', 'good'), ('Amrit', 'अमृत', 'good'),
  ('Kaal', 'काल', 'bad'), ('Shubh', 'शुभ', 'good'), ('Rog', 'रोग', 'bad'),
];
// The server's tables, Sunday first.
const _dayStart = [0, 3, 6, 2, 5, 1, 4];
const _kaals = {
  'rahu_kaal': ('Rahu Kaal', 'राहु काल', [8, 2, 7, 5, 6, 4, 3]),
  'gulika_kaal': ('Gulika Kaal', 'गुलिक काल', [7, 6, 5, 4, 3, 2, 1]),
  'yamaganda': ('Yamaganda', 'यमगण्ड', [4, 3, 2, 1, 7, 6, 5]),
};

String _hhmm(DateTime t) {
  final ist = t.toUtc().add(const Duration(hours: 5, minutes: 30));
  return '${ist.hour.toString().padLeft(2, '0')}:${ist.minute.toString().padLeft(2, '0')}';
}

ChoghadiyaSlot _slot((String, String, String) n, DateTime a, DateTime b, {bool night = false}) => ChoghadiyaSlot(
      name: Named(n.$1, n.$2),
      start: _hhmm(a),
      end: _hhmm(b),
      startAt: a,
      endAt: b,
      nature: n.$3,
      night: night,
    );

DaySpan _span(String key, String en, String hi, DateTime a, DateTime b) =>
    DaySpan(key: key, name: Named(en, hi), start: _hhmm(a), end: _hhmm(b), startAt: a, endAt: b);

/// A Delhi day as the server builds it: eight day slots from 07:19 to 17:48 (clocks as in the design), the kaals on
/// the same eighths.
/// [weekday] counts from Sunday (Friday 1 Jan 2027 is 5). [shift] moves every instant but keeps the shown clock.
MuhurtaDetail delhiDay({int weekday = 5, Duration shift = Duration.zero, DateTime? date}) {
  const cuts = ['07:19:11', '08:38:05', '09:57:02', '11:15:58', '12:34:10', '13:52:20', '15:11:10', '16:30:02', '17:48:40'];
  DateTime day(int i) => DateTime.parse('2027-01-01T${cuts[i]}+05:30');
  final rise = day(0);
  final length = day(8).difference(rise);
  DateTime night(int i) => day(8).add((const Duration(hours: 24) - length) * (i / 8));
  ChoghadiyaSlot slot(int i, bool isNight) {
    final start = _dayStart[weekday];
    final n = _cycle[(isNight ? start + 5 - 2 * i : start + i) % 7];
    final a = isNight ? night(i) : day(i), b = isNight ? night(i + 1) : day(i + 1);
    final s = _slot(n, a, b, night: isNight);
    return ChoghadiyaSlot(name: s.name, start: s.start, end: s.end, startAt: a.add(shift), endAt: b.add(shift), nature: s.nature, night: isNight);
  }

  DaySpan span(String key, String en, String hi, DateTime a, DateTime b) =>
      DaySpan(key: key, name: Named(en, hi), start: _hhmm(a), end: _hhmm(b), startAt: a.add(shift), endAt: b.add(shift));

  final on = date ?? DateTime(2027, 1, 1);
  return MuhurtaDetail(
    date: on,
    sunrise: '07:19',
    sunset: '17:48',
    tithi: const Named('Navami', 'नवमी'),
    paksha: 'krishna',
    nakshatra: const Named('Hasta', 'हस्त'),
    choghadiya: [for (var i = 0; i < 8; i++) slot(i, false), for (var i = 0; i < 8; i++) slot(i, true)],
    spans: [
      for (final MapEntry(:key, :value) in _kaals.entries) span(key, value.$1, value.$2, day(value.$3[weekday] - 1), day(value.$3[weekday])),
      if (weekday != 3) span('abhijit', 'Abhijit Muhurat', 'अभिजीत मुहूर्त', rise.add(length * (7 / 15)), rise.add(length * (8 / 15))),
    ],
    muhurtas: const [],
    task: MuhurtaDay(
      date: on,
      rating: 'good',
      avoid: const [],
      windows: [
        MuhurtaWindow(
          start: '13:11',
          end: '13:52',
          startAt: DateTime.parse('2027-01-01T13:11:00+05:30').add(shift),
          endAt: DateTime.parse('2027-01-01T13:52:00+05:30').add(shift),
          reasons: const [Named('Shubh choghadiya', 'शुभ चौघड़िया')],
        ),
      ],
    ),
  );
}

List<SlotVerdict> _verdicts(MuhurtaDetail d) => [for (final x in d.choghadiya) slotVerdict(x, d.spans)];

/// Today's page shows the Delhi Friday, moved so that the real "now" falls at [at] of that day.
class _Delhi extends FakeApi {
  _Delhi({this.at = '11:31'});
  final String at;

  @override
  Future<MuhurtaDetail> muhurtaDay(String task, DateTime date, {int? placeId, String? direction}) async {
    muhurtaDayCalls.add((task, date));
    final shift = DateTime.now().difference(DateTime.parse('2027-01-01T$at:00+05:30'));
    return delhiDay(shift: shift + Duration(days: date.difference(today()).inDays), date: date);
  }
}

const _veryGood = 'd-09:57', _good = 'd-12:34', _rahu = 'd-11:15', _char = 'd-16:30';

Future<void> _tapRow(WidgetTester tester, String slot) async {
  await tester.ensureVisible(k('mu-slot-$slot'));
  await tester.pumpAndSettle();
  await tester.tap(k('mu-slot-$slot'));
  await tester.pumpAndSettle();
}

Future<void> _closeSheet(WidgetTester tester) async {
  Navigator.of(tester.element(k('mu-sheet'))).pop();
  await tester.pumpAndSettle();
}

Finder _inRow(String slot, String text) => find.descendant(of: k('mu-slot-$slot'), matching: find.text(text));
Finder _inSheet(String text) => find.descendant(of: k('mu-sheet'), matching: find.text(text));

void main() {
  group('verdict', () {
    test('Friday 1 January 2027 in Delhi, as in the design', () {
      expect(_verdicts(delhiDay()).take(8), [
        SlotVerdict.smallThings, // Char
        SlotVerdict.goEasy, // Gulika, on Labh
        SlotVerdict.veryGood, // Amrit
        SlotVerdict.noNewStarts, // Rahu, on Kaal
        SlotVerdict.good, // Shubh
        SlotVerdict.goEasy, // Yamaganda and Rog
        SlotVerdict.goEasy, // Udveg
        SlotVerdict.smallThings, // Char
      ]);
    });

    test('a best window never lies in a bad slot, and caution is the server rule on every weekday', () {
      final friday = delhiDay();
      for (final w in friday.task.windows) {
        for (final x in friday.choghadiya) {
          final overlap = (w.endAt.isBefore(x.endAt) ? w.endAt : x.endAt).difference(w.startAt.isAfter(x.startAt) ? w.startAt : x.startAt);
          if (overlap > const Duration(minutes: 2)) expect(slotVerdict(x, friday.spans).isBad, isFalse, reason: x.range);
        }
      }
      for (var weekday = 0; weekday < 7; weekday++) {
        final d = delhiDay(weekday: weekday);
        for (final (i, x) in d.choghadiya.indexed) {
          // muhurta.py: a stretch is blocked by a bad choghadiya or by Rahu Kaal, Yamaganda or Gulika.
          final blocked = const {'Udveg', 'Kaal', 'Rog'}.contains(x.name.en) || (!x.night && _kaals.values.any((v) => v.$3[weekday] == i + 1));
          expect(slotVerdict(x, d.spans).isBad, blocked, reason: 'weekday $weekday ${x.range} ${x.name.en}');
        }
      }
    });

    test('a best window right beside a Rahu Kaal edge stays out of the Rahu row', () {
      final d = delhiDay(); // Rahu Kaal is 11:15:58 to 12:34:10
      DateTime at(String clock) => DateTime.parse('2027-01-01T$clock:00+05:30');
      // As the server rounds: a window ends at the minute below the edge, or starts at the minute above it.
      for (final (from, to, row) in [('10:30', '11:15', 2), ('12:35', '13:30', 4)]) {
        for (final (i, x) in d.choghadiya.indexed) {
          final end = at(to).isBefore(x.endAt) ? at(to) : x.endAt;
          final start = at(from).isAfter(x.startAt) ? at(from) : x.startAt;
          if (end.difference(start) > const Duration(minutes: 2)) {
            expect(i, row);
            expect(slotVerdict(x, d.spans).isBad, isFalse);
          }
        }
      }
      expect(_verdicts(d).sublist(2, 5), [SlotVerdict.veryGood, SlotVerdict.noNewStarts, SlotVerdict.good]);
    });

    test('Wednesday has no Abhijit and needs none', () {
      final d = delhiDay(weekday: 3);
      expect(d.spans.map((x) => x.key), isNot(contains('abhijit')));
      expect(_verdicts(d)[4], SlotVerdict.noNewStarts); // Rahu Kaal is the fifth eighth on Wednesday
    });

    test('touching, or a minute or two of rounding, is no overlap', () {
      final a = DateTime(2027, 1, 1, 10), b = DateTime(2027, 1, 1, 11);
      final slot = _slot(_cycle[3], a, b); // Amrit
      SlotVerdict rahu(DateTime from, DateTime to) => slotVerdict(slot, [_span('rahu_kaal', 'Rahu Kaal', 'राहु काल', from, to)]);
      const hour = Duration(hours: 1), two = Duration(minutes: 2), three = Duration(minutes: 3);
      expect(rahu(b, b.add(hour)), SlotVerdict.veryGood);
      expect(rahu(a.subtract(hour), a), SlotVerdict.veryGood);
      expect(rahu(b.subtract(two), b.add(hour)), SlotVerdict.veryGood);
      expect(rahu(a.subtract(hour), a.add(two)), SlotVerdict.veryGood);
      expect(rahu(b.subtract(three), b.add(hour)), SlotVerdict.noNewStarts);
      expect(rahu(a.subtract(hour), a.add(three)), SlotVerdict.noNewStarts);
      expect(slotVerdict(slot, [_span('abhijit', 'Abhijit Muhurat', 'अभिजीत मुहूर्त', a, b)]), SlotVerdict.veryGood);
    });

    test('an unknown name goes by its nature', () {
      final a = DateTime(2027, 1, 1, 10), b = DateTime(2027, 1, 1, 11);
      SlotVerdict of(String nature) => slotVerdict(_slot(('New', 'नया', nature), a, b), const []);
      expect(of('good'), SlotVerdict.good);
      expect(of('neutral'), SlotVerdict.smallThings);
      expect(of('bad'), SlotVerdict.goEasy);
    });
  });

  testWidgets('the day, hour by hour: one answer a row, NOW on the running one, earlier rows dimmed', (tester) async {
    final semantics = tester.ensureSemantics();
    await openMuhurta(tester, api: _Delhi());
    expect(find.text('Good timings'), findsOneWidget);
    expect(find.text('Your day, hour by hour'), findsOneWidget);
    expect(_inRow('d-07:19', 'Okay for small things'), findsOneWidget);
    expect(_inRow('d-08:38', 'Go easy'), findsOneWidget);
    expect(_inRow(_veryGood, 'Very good time'), findsOneWidget);
    expect(_inRow(_rahu, 'No new starts'), findsOneWidget);
    expect(_inRow(_good, 'Good time'), findsOneWidget);
    expect(find.descendant(of: k('mu-slot-$_rahu'), matching: k('mu-now')), findsOneWidget);
    expect(k('mu-now'), findsOneWidget);
    // past rows are quieter, with their words still at 4.5:1 or better
    Color ink(String slot, String text) => tester.widget<Text>(_inRow(slot, text)).style!.color!;
    expect(ink(_veryGood, 'Very good time'), Night.muted);
    expect(ink(_good, 'Good time'), Night.text);
    expect(find.ancestor(of: _inRow(_veryGood, 'Very good time'), matching: find.byWidgetPredicate((w) => w is Opacity && w.opacity < 1)), findsNothing);
    expect((Night.muted.computeLuminance() + .05) / (Night.surface.computeLuminance() + .05), greaterThanOrEqualTo(4.5));
    expect(find.bySemanticsLabel('NOW, No new starts, 11:15–12:34'), findsOneWidget);
    expect(tester.getSize(k('mu-slot-$_good')).height, greaterThanOrEqualTo(48));
    semantics.dispose();
  });

  testWidgets('the night rows are closed by day, and open and close with the button', (tester) async {
    await openMuhurta(tester, api: _Delhi());
    expect(k('mu-slot-n-17:48'), findsNothing);
    await tapKey(tester, const ValueKey('mu-tonight'));
    expect(k('mu-slot-n-17:48'), findsOneWidget);
    expect(find.text('Show less'), findsOneWidget);
    await tapKey(tester, const ValueKey('mu-tonight'));
    expect(k('mu-slot-n-17:48'), findsNothing);
    expect(find.text('Show tonight'), findsOneWidget);
  });

  testWidgets('at night the night rows are open from the start', (tester) async {
    await openMuhurta(tester, api: _Delhi(at: '18:10'));
    expect(find.descendant(of: k('mu-slot-n-17:48'), matching: k('mu-now')), findsOneWidget);
    await tapKey(tester, const ValueKey('mu-tonight'));
    expect(k('mu-slot-n-17:48'), findsNothing);
  });

  testWidgets('before sunrise the slot still running from last night is the NOW row', (tester) async {
    final api = await openMuhurta(tester, api: _Delhi(at: '05:00')); // today's day starts at 07:19
    expect(api.muhurtaDayCalls.last.$2, DateTime(today().year, today().month, today().day - 1));
    expect(find.descendant(of: k('mu-last-night'), matching: k('mu-now')), findsOneWidget);
    expect(k('mu-now'), findsOneWidget);
    expect(k('mu-slot-n-17:48'), findsNothing);
    await tester.tap(k('mu-last-night'));
    await tester.pumpAndSettle();
    // after midnight: the note carries that date, not the day the night began
    await tester.tap(k('mu-slot-ask'));
    await tester.pumpAndSettle();
    expect(find.textContaining(DateFormat('d MMM y').format(today())), findsWidgets);
  });

  testWidgets('a past day has no NOW, and its rows still open', (tester) async {
    await openMuhurta(tester, api: _Delhi());
    await tester.tap(k('mu-prev'));
    await tester.pumpAndSettle();
    expect(k('mu-now'), findsNothing);
    await _tapRow(tester, _good);
    expect(_inSheet('Good time'), findsOneWidget);
    expect(k('mu-slot-remind'), findsNothing);
  });

  testWidgets('a slot for small things has nothing to avoid', (tester) async {
    await openMuhurta(tester, api: _Delhi());
    await _tapRow(tester, _char);
    expect(_inSheet('Travel, errands and everyday work.'), findsOneWidget);
    expect(_inSheet('Better to avoid'), findsNothing);
  });

  testWidgets('a row opens its sheet, and a reminder is offered only for a good or okay slot still to come', (tester) async {
    await openMuhurta(tester, api: _Delhi());
    await _tapRow(tester, _rahu);
    expect(_inSheet('No new starts'), findsOneWidget);
    expect(_inSheet('Everyday work, and things already going on.'), findsOneWidget);
    expect(_inSheet('Better to avoid'), findsOneWidget);
    expect(_inSheet('Rahu Kaal and Kaal choghadiya'), findsOneWidget);
    expect(k('mu-slot-remind'), findsNothing); // bad, and already running
    await _closeSheet(tester);

    await _tapRow(tester, _veryGood); // good, but past
    expect(_inSheet('Almost any important work.'), findsOneWidget);
    expect(_inSheet('Better to avoid'), findsNothing);
    expect(k('mu-slot-remind'), findsNothing);
    await _closeSheet(tester);

    await _tapRow(tester, 'd-13:52'); // to come, but go easy
    expect(_inSheet('Yamaganda and Rog choghadiya'), findsOneWidget);
    expect(k('mu-slot-remind'), findsNothing);
    await _closeSheet(tester);

    await _tapRow(tester, _good);
    expect(_inSheet('Puja, family events and new beginnings.'), findsOneWidget);
    await tester.tap(k('mu-slot-remind'));
    await tester.pumpAndSettle();
    final set = reminderLog.scheduled.singleWhere((e) => e.body == '12:34–13:52');
    expect(set.title, 'Good time opens in 15 min');
    expect(find.textContaining('Reminder set for'), findsOneWidget);
    await _closeSheet(tester);

    await _tapRow(tester, _char);
    expect(k('mu-slot-remind'), findsOneWidget);
  });

  testWidgets('with notifications off the sheet closes so the message can be read', (tester) async {
    await openMuhurta(tester, api: _Delhi());
    reminderLog.allow = false;
    await _tapRow(tester, _good);
    await tester.tap(k('mu-slot-remind'));
    await tester.pumpAndSettle();
    expect(k('mu-sheet'), findsNothing);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('Ask Dhruv leaves the page with the time as the topic', (tester) async {
    await openMuhurta(tester, api: _Delhi());
    await _tapRow(tester, _good);
    await tester.tap(k('mu-slot-ask'));
    await tester.pumpAndSettle();
    expect(k('mu-sheet'), findsNothing);
    expect(find.textContaining('Good time · 12:34–13:52'), findsWidgets);
  });

  testWidgets('Full panchang details keeps the choghadiya names, the special times and the muhurtas', (tester) async {
    await openMuhurta(tester);
    for (final key in ['mu-choghadiya', 'mu-special', 'mu-fifteen']) {
      expect(k(key), findsNothing);
    }
    await tapKey(tester, const ValueKey('mu-panchang'));
    expect(find.text('Panchang details'), findsOneWidget);
    expect(find.text('Choghadiya through the day'), findsOneWidget);
    expect(find.descendant(of: k('mu-choghadiya'), matching: find.text('Shubh')), findsWidgets);
    await tester.scrollUntilVisible(k('mu-special'), 400, scrollable: find.byType(Scrollable).last);
    expect(find.text('10:53–12:09'), findsOneWidget);
    await tester.scrollUntilVisible(k('mu-fifteen'), 400, scrollable: find.byType(Scrollable).last);
    expect(find.text('6 of 15 · day'), findsOneWidget);
    expect(find.text('Vishvedeva'), findsOneWidget);
  });

  testWidgets('in Hindi the rows and the sheet are in Hindi', (tester) async {
    await openMuhurta(tester, api: _Delhi(), prefs: {'lang': 'hi'});
    expect(find.text('शुभ समय'), findsOneWidget);
    expect(find.text('आपका दिन, घंटे के हिसाब से'), findsOneWidget);
    expect(_inRow(_rahu, 'नया काम शुरू न करें'), findsOneWidget);
    expect(_inRow(_rahu, 'अभी'), findsOneWidget);
    await _tapRow(tester, _rahu);
    expect(_inSheet('राहु काल और काल चौघड़िया'), findsOneWidget);
    expect(find.text('इस समय के बारे में ध्रुव से पूछें'), findsOneWidget);
  });

  for (final lang in ['en', 'hi']) {
    testWidgets('fits a small phone with 200% text: $lang', (tester) async {
      await openMuhurta(tester, api: _Delhi(), prefs: {'lang': lang});
      // Large text only from here: the Today tab behind is not what this checks.
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.physicalSize = const Size(960, 12000); // 320 wide
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('mu-tonight'));
      expect(tester.takeException(), isNull);
      tester.view.physicalSize = const Size(960, 1920);
      await tester.pumpAndSettle();
      // With large text the hours can start below the part of the list that is built: scroll to them as a person would.
      if (k('mu-slot-$_good').evaluate().isEmpty) {
        await tester.scrollUntilVisible(k('mu-slot-$_good'), 300,
            scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last);
      }
      await _tapRow(tester, _good);
      expect(tester.takeException(), isNull);
    });
  }

  for (final lang in ['en', 'hi']) {
    testWidgets('pictures: $lang', skip: Platform.environment['SCREENSHOTS'] != '1', (tester) async {
      await tester.runAsync(loadFonts);
      Future<void> shot(String name) =>
          expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('/tmp/simple-timings/${name}_$lang.png')));
      await openMuhurta(tester, api: _Delhi(), prefs: {'lang': lang});
      tester.view.physicalSize = const Size(1080, 3900);
      await tester.pumpAndSettle();
      await shot('page');
      tester.view.physicalSize = const Size(1080, 2340);
      await tester.pumpAndSettle();
      await _tapRow(tester, _rahu);
      await shot('sheet_bad');
      await _closeSheet(tester);
      await _tapRow(tester, _good);
      await shot('sheet_good');
      await _closeSheet(tester);
      await tapKey(tester, const ValueKey('mu-panchang'));
      await shot('panchang');
    });

    testWidgets('pictures before sunrise: $lang', skip: Platform.environment['SCREENSHOTS'] != '1', (tester) async {
      await tester.runAsync(loadFonts);
      await openMuhurta(tester, api: _Delhi(at: '05:00'), prefs: {'lang': lang});
      tester.view.physicalSize = const Size(1080, 3900);
      await tester.pumpAndSettle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('/tmp/simple-timings/before_sunrise_$lang.png')));
    });
  }
}
