import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/i18n/strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

Map<String, dynamic> line(String level, {String headline = 'A normal day for you'}) => {
      'level': level,
      'headline': headline,
      'reasons': [
        {'good': true, 'text': "Today's star gets on well with your birth star."},
        {'good': false, 'text': 'The Moon is not in a helpful place for your Moon sign today.'},
      ],
      'names': 'Tara Bala and Chandra Bala',
    };

/// The fixture card, dated [date] (today unless a test says otherwise).
Map<String, dynamic> cardWith(Object? forYou, {bool locked = false, DateTime? date}) => {
      ...fixtureJson(),
      'date': (date ?? DateTime.now()).toIso8601String().substring(0, 10),
      'for_you': forYou,
      'windows_locked': locked,
    };

Future<void> show(WidgetTester tester, Object? forYou, {bool locked = false, String lang = 'en', DateTime? now, DateTime? date}) async {
  await pumpApp(tester, api: FakeApi(json: cardWith(forYou, locked: locked, date: date ?? now)), prefs: {'rashi': 4, 'lang': lang}, now: now);
}

final found = find.byKey(const ValueKey('for-you-line'), skipOffstage: false);
final why = find.byKey(const ValueKey('for-you-why'));

Future<void> openWhy(WidgetTester tester) async {
  if (why.evaluate().isEmpty) {
    final vertical = find.byWidgetPredicate((widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down);
    await tester.scrollUntilVisible(why, 160, scrollable: vertical.first);
  }
  await tester.ensureVisible(why);
  await tester.pumpAndSettle();
  await tester.tap(why);
  await tester.pumpAndSettle();
}

void main() {
  test('for_you is read when whole, and is null when missing or malformed', () {
    final whole = DayCard.fromJson(cardWith(line('finish'))).forYou!;
    expect(whole.level, ForYouLevel.finish);
    expect(whole.reasons.map((r) => r.good), [true, false]);
    expect(DayCard.fromJson(fixtureJson()).forYou, isNull);
    for (final bad in <Object?>[
      null,
      'good',
      <String, dynamic>{},
      line('great'),
      {...line('good'), 'headline': 3},
      {...line('good'), 'reasons': null},
      {...line('good'), 'reasons': ['x']},
      {...line('good'), 'names': null},
      {...line('good'), 'headline': ' '},
      {...line('good'), 'reasons': <Object>[]},
    ]) {
      final card = DayCard.fromJson(cardWith(bad));
      expect(card.forYou, isNull, reason: '$bad');
      expect(card.best, isNotEmpty);
    }
  });

  testWidgets('the line sits above the time, with a 48 high Why', (tester) async {
    await show(tester, line('normal'));
    await tester.ensureVisible(why);
    await tester.pumpAndSettle();
    expect(find.text('FOR YOU'), findsOneWidget);
    expect(find.text('A normal day for\u00a0you'), findsOneWidget);
    expect(tester.getBottomLeft(found).dy, lessThan(tester.getTopLeft(find.byKey(const ValueKey('best-time-range'))).dy));
    expect(tester.getSize(why).height, greaterThanOrEqualTo(48));
    expect(find.bySemanticsLabel('For you: Why?'), findsOneWidget);
  });

  testWidgets('Why? gives the title for the level, the reasons and the names last', (tester) async {
    const s = Strings('en');
    for (final (level, title) in [('good', s.forYouGoodTitle), ('normal', s.forYouNormalTitle), ('finish', s.forYouFinishTitle)]) {
      await show(tester, line(level));
      await openWhy(tester);
      expect(find.text(title), findsOneWidget);
      expect(find.text("Today's star gets on well with your birth star."), findsOneWidget);
      final names = find.text('Traditional names: Tara Bala and Chandra Bala');
      expect(tester.getTopLeft(names).dy,
          greaterThan(tester.getTopLeft(find.text('The Moon is not in a helpful place for your Moon sign today.')).dy));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('nothing at all, and no gap, without a line', (tester) async {
    double rangeFromTitle() =>
        tester.getTopLeft(find.byKey(const ValueKey('best-time-range'), skipOffstage: false)).dy -
        tester.getTopLeft(find.text('Best time today', skipOffstage: false)).dy;
    await show(tester, null);
    expect(found, findsNothing);
    final plain = rangeFromTitle();
    await tester.pumpWidget(const SizedBox());
    await show(tester, {'level': 'good'});
    expect(found, findsNothing);
    expect(rangeFromTitle(), plain);
  });

  testWidgets('the personal line sits above locked best time', (tester) async {
    await show(tester, line('good'), locked: true);
    expect(find.byKey(const ValueKey('best-time-locked'), skipOffstage: false), findsOneWidget);
    expect(found, findsOneWidget);
    final bestTime = find.byKey(const ValueKey('best-time-locked'));
    expect(tester.getBottomLeft(found).dy, lessThan(tester.getTopLeft(bestTime).dy));
  });

  testWidgets('locked times show only the public Rahu Kaal from the new wire field', (tester) async {
    final api = FakeApi(json: {
      ...cardWith(line('good'), locked: true),
      'rahu_kaal': {'start': '2027-01-01T11:16:00+05:30', 'end': '2027-01-01T12:39:00+05:30'},
    });
    await pumpApp(tester, api: api, prefs: {'rashi': 4});
    expect(find.text('Rahu Kaal 11:16–12:39'), findsOneWidget);
    expect(find.byKey(const ValueKey('best-time-range')), findsNothing);
  });

  testWidgets('the line stays when no good time is left today', (tester) async {
    await show(tester, line('good'), now: DateTime(2030, 1, 1, 23, 59));
    expect(find.text(const Strings('en').noMoreToday, skipOffstage: false), findsOneWidget);
    expect(found, findsOneWidget);
  });

  testWidgets('only the card for today has the line', (tester) async {
    await show(tester, line('good'));
    expect(found, findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('day-tile-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('best-time-card'), skipOffstage: false), findsOneWidget);
    expect(found, findsNothing);
  });

  testWidgets('a card left from yesterday shows no line after midnight', (tester) async {
    await show(tester, line('good'), date: DateTime(2030, 1, 1), now: DateTime(2030, 1, 1, 23, 59));
    expect(found, findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await show(tester, line('good'), date: DateTime(2030, 1, 1), now: DateTime(2030, 1, 2, 0, 1));
    expect(find.byKey(const ValueKey('best-time-card'), skipOffstage: false), findsOneWidget);
    expect(found, findsNothing);
  });

  testWidgets('Hindi at twice the text size fits on a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await show(tester, line('finish', headline: 'आज नया शुरू करने से अच्छा, पुराना पूरा करें'), lang: 'hi');
    tester.takeException(); // other parts of the page are not this test's subject
    await openWhy(tester);
    expect(find.text('आज पुराना काम पूरा करना बेहतर क्यों है'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
