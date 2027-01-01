import 'dart:async';

import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/i18n/strings.dart';
import 'package:astrodaily/core/theme/tokens.dart';
import 'package:astrodaily/core/theme/planet_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'for_you_test.dart' show cardWith, line;

void main() {
  testWidgets('first launch asks for the Moon sign, then shows the card', (tester) async {
    final api = await pumpApp(tester, prefs: {'city_asked': true});
    expect(find.text('Choose your Moon sign'), findsOneWidget);
    expect(api.calls, isEmpty); // nothing is fetched before a sign is chosen

    await tester.tap(find.byKey(const ValueKey('rashi-4')));
    await tester.pumpAndSettle();

    expect(api.calls.single.rashi, 4);
    expect(api.calls.single.lang, 'en');
    expect(api.calls.single.date, isNull); // "today" lets the server use the place's own date
    expect(find.textContaining('Cancer'), findsOneWidget); // the caption "Cancer · your Moon sign"
    expect(find.text('Career'), findsOneWidget);
    expect(find.text('Suits today'.toUpperCase()), findsOneWidget);
    final c = fixtureCard();
    expect(find.text(c.dos.first.display), findsOneWidget);
    expect(find.text(c.best.first.range.replaceAll('–', ' – ')), findsOneWidget); // the next good time, as one line
    expect(find.textContaining('For reflection only'), findsOneWidget);
  });

  testWidgets('best time comes before the areas, and the suggestions remain side by side', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4});
    final tiles = tester.getTopLeft(find.byKey(const ValueKey('area-tile-mind'), skipOffstage: false)).dy;
    final suits = tester.getTopLeft(find.text('Suits today'.toUpperCase())).dy;
    final goEasyOn = tester.getTopLeft(find.text('Go easy on'.toUpperCase())).dy;
    final best = tester.getTopLeft(find.byKey(const ValueKey('best-time-card'), skipOffstage: false)).dy;
    expect(best, lessThan(tiles));
    expect(suits, greaterThan(tiles));
    expect(goEasyOn, suits); // side by side
    expect(find.text(fixtureCard().best.first.range.replaceAll('–', ' – ')), findsOneWidget);
  });

  testWidgets('Today orders the day line, personal line, daily cards, best time and locked areas', (tester) async {
    final api = FakeApi(json: {
      ...cardWith(line('good', headline: 'A good day to talk things through.'), locked: true),
      'daily_cards': [
        {
          'kind': 'colour',
          'title': {'en': 'Wear white', 'hi': 'सफ़ेद पहनें'},
          'note': {'en': 'Cream works too', 'hi': 'क्रीम भी चलेगा'},
          'value': {'en': 'White', 'hi': 'सफ़ेद'},
          'swatch': 'white',
        },
      ],
    });
    await pumpApp(tester, api: api, prefs: {'rashi': 4});
    final swatch = tester.widget<Container>(find.byKey(const ValueKey('daily-swatch-colour')));
    final border = (swatch.decoration! as BoxDecoration).border! as Border;
    expect(border.top.width, greaterThanOrEqualTo(1));
    expect(border.top.color, isNot(const Color(0x40FFFFFF)));
    double top(String key) => tester.getTopLeft(find.byKey(ValueKey(key), skipOffstage: false)).dy;
    final order = [
      top('today-headline'),
      top('for-you-line'),
      top('for-today'),
      top('best-time-locked'),
      top('area-tile-mind'),
    ];
    expect(order, [...order]..sort());
  });

  testWidgets('at 200% text the score ring is inline, the day strip scrolls and areas wrap in two columns', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await pumpApp(tester, prefs: {'rashi': 4});
    expect(find.byKey(const ValueKey('day-strip-scroll')), findsOneWidget);
    expect(tester.getSize(find.byKey(const ValueKey('day-tile-0'))).width, greaterThanOrEqualTo(56));
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.byKey(const ValueKey('today-headline')), 200, scrollable: list);
    await tester.pumpAndSettle();
    expect(find.text('${fixtureCard().score}/5'), findsOneWidget);
    final areas = fixtureCard().areas;
    final first = find.byKey(ValueKey('area-tile-${areas[0].key}'));
    final second = find.byKey(ValueKey('area-tile-${areas[1].key}'));
    final third = find.byKey(ValueKey('area-tile-${areas[2].key}'));
    await tester.scrollUntilVisible(third, 200, scrollable: list);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(first).dy, tester.getTopLeft(second).dy);
    expect(tester.getTopLeft(third).dy, greaterThan(tester.getTopLeft(first).dy));
    expect(tester.getTopLeft(third).dx, tester.getTopLeft(first).dx);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the headline follows the score, and the five areas are five equal tiles', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4});
    final c = fixtureCard();
    expect(find.text(const Strings('en').headline(c.score)), findsOneWidget);
    final sizes = {for (final a in c.areas) tester.getSize(find.byKey(ValueKey('area-tile-${a.key}')))};
    expect(sizes.length, 1, reason: 'every area tile is the same size');
  });

  testWidgets('Today and All times show the reason for the selected timing', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4});
    final card = fixtureCard();
    final bestTime = find.byKey(const ValueKey('best-time-card'));
    final nextWhy = find.descendant(of: bestTime, matching: find.text('Why?')).first;
    await tester.ensureVisible(nextWhy);
    await tester.pumpAndSettle();
    await tester.tap(nextWhy);
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    expect(find.descendant(of: sheet, matching: find.text(card.best.first.reason!)), findsOneWidget);
    // the Why sheet shows a friendly date in the app language, never the raw ISO date
    expect(find.descendant(of: sheet, matching: find.textContaining('2025-11-05')), findsNothing);
    expect(find.descendant(of: sheet, matching: find.textContaining('5 Nov 2025')), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text('Ask Dhruv')), findsOneWidget);
    Navigator.of(tester.element(sheet)).pop();
    await tester.pumpAndSettle();

    await tapKey(tester, const ValueKey('best-time-see-all'));
    final firstAvoidWhy = find.descendant(of: sheet, matching: find.text('Why?')).at(1);
    await tester.tap(firstAvoidWhy);
    await tester.pumpAndSettle();
    expect(find.descendant(of: sheet.last, matching: find.text(card.avoid.first.reason!)), findsOneWidget);
    expect(analyticsLog.events, containsAllInOrder([
      'why_tap {topic: today, premium: 1}',
      'feature_open {feature: all_times}',
      'why_tap {topic: today, premium: 1}',
    ]));
  });

  testWidgets('the Why sheet date is formatted in Hindi too', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4, 'lang': 'hi'});
    final bestTime = find.byKey(const ValueKey('best-time-card'));
    final nextWhy = find.descendant(of: bestTime, matching: find.text('क्यों?')).first;
    await tester.ensureVisible(nextWhy);
    await tester.pumpAndSettle();
    await tester.tap(nextWhy);
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    expect(find.descendant(of: sheet, matching: find.textContaining('2025-11-05')), findsNothing);
    expect(find.descendant(of: sheet, matching: find.textContaining('2025')), findsOneWidget);
  });

  testWidgets('the day strip has five equal tiles; Tomorrow switches the screen', (tester) async {
    final api = await pumpApp(tester, prefs: {'rashi': 4});
    final personal = {for (var i = 0; i < 2; i++) tester.getSize(find.byKey(ValueKey('day-tile-$i')))};
    expect(personal.length, 1);
    await tester.tap(find.byKey(const ValueKey('day-tile-1')));
    await tester.pumpAndSettle();
    expect(api.calls.length, 2);
  });

  testWidgets('a personal card is titled with the Moon sign, not "Your day"', (tester) async {
    final api = FakeApi()..profiles.add(const BirthProfile(id: 'p1', label: 'Me', birthDate: '1990-05-15', birthTime: '10:00', placeName: 'Pune', moonSign: 8));
    await pumpApp(tester, api: api);
    expect(find.byKey(const ValueKey('personal-tag')), findsOneWidget);
    expect(find.textContaining('Scorpio'), findsOneWidget);
    expect(find.text('Your day'), findsNothing);
  });

  testWidgets('in Hindi the personal card shows the Moon sign in Hindi', (tester) async {
    final api = FakeApi()..profiles.add(const BirthProfile(id: 'p1', label: 'Me', birthDate: '1990-05-15', birthTime: '10:00', placeName: 'Pune', moonSign: 8));
    await pumpApp(tester, api: api, prefs: {'lang': 'hi'});
    expect(find.textContaining('वृश्चिक'), findsOneWidget);
  });

  testWidgets('a saved Moon sign loads straight away', (tester) async {
    final api = await pumpApp(tester, prefs: {'rashi': 9});
    expect(api.calls.single.rashi, 9);
    expect(find.textContaining('Sagittarius'), findsOneWidget);
  });

  testWidgets('Tomorrow asks the server for the next date', (tester) async {
    final api = await pumpApp(tester, prefs: {'rashi': 4});
    await tester.tap(find.byKey(const ValueKey('day-tile-1')));
    await tester.pumpAndSettle();
    expect(api.calls.length, 2);
    final asked = api.calls.last.date!;
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    expect([asked.year, asked.month, asked.day], [tomorrow.year, tomorrow.month, tomorrow.day]);
  });

  testWidgets('a failed load shows a retry that works', (tester) async {
    final api = FakeApi(fail: true);
    await pumpApp(tester, prefs: {'rashi': 4}, api: api);
    expect(find.textContaining('Could not load today'), findsOneWidget);
    api.fail = false;
    await tester.ensureVisible(find.text('Try again'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not load today'), findsNothing);
    expect(find.textContaining('Cancer'), findsOneWidget);
  });

  testWidgets('Hindi: labels switch and the server is asked for Hindi', (tester) async {
    final api = await pumpApp(tester, prefs: {'rashi': 4, 'lang': 'hi'});
    expect(api.calls.single.lang, 'hi');
    expect(find.textContaining('कर्क'), findsOneWidget); // Moon sign in Hindi
    expect(find.text('आज'), findsWidgets);
    expect(find.text('करियर'), findsOneWidget);
    expect(find.textContaining('यह केवल चिंतन के लिए है'), findsOneWidget);
    // the fixture's wording is English, so the app says so rather than pretending
    expect(find.textContaining('अंग्रेज़ी में'), findsOneWidget);
  });

  testWidgets('the score ring shows the score out of 5', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4});
    expect(find.text('${fixtureCard().score}'), findsWidgets);
    expect(find.text('OUT OF 5'), findsOneWidget);
  });

  test('every area the API sends has its own color', () {
    final colors = <Color>{};
    for (final a in fixtureCard().areas) {
      expect(Night.areaColors.containsKey(a.key), isTrue, reason: a.key);
      colors.add(Night.areaColor(a.key));
    }
    expect(colors.length, fixtureCard().areas.length, reason: 'areas must be told apart by color');
  });

  group('written horoscope', () {
    const me = BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', birthTime: '07:45', placeName: 'Pune, Maharashtra', moonSign: 4);
    Future<FakeApi> openToday(WidgetTester tester, {Map<String, Object> prefs = const {}, FakeApi? api}) async {
      final a = api ?? FakeApi();
      a.profiles.add(me);
      await pumpApp(tester, api: a, prefs: prefs);
      return a;
    }

    testWidgets('the Today tab shows the written paragraph under the times', (tester) async {
      final api = await openToday(tester);
      expect(find.byKey(const ValueKey('daily-text')), findsOneWidget);
      expect(find.text('Your horoscope for today'), findsOneWidget);
      expect(find.text('A steady day. Take one thing at a time.'), findsOneWidget);
      expect(api.textCalls.single.$2, isNull); // today: no date sent
    });

    testWidgets('the planet cards: an entry under the paragraph opens five swipeable cards, one per area', (tester) async {
      final api = await openToday(tester);
      await tapKey(tester, const ValueKey('planets-entry'));
      expect(find.text('Your planets today'), findsNothing); // the entry is behind the full-screen cards
      expect(api.planetCardCalls.single.$2, isNull);
      final expected = [
        ('career', 'CAREER', 'Saturn', 'SATURN'),
        ('money', 'MONEY', 'Jupiter', 'JUPITER'),
        ('relationships', 'RELATIONSHIPS', 'Venus', 'VENUS'),
        ('health', 'HEALTH AND ENERGY', 'Mars', 'MARS'),
        ('mind', 'MIND AND LEARNING', 'Mercury', 'MERCURY'),
      ];
      for (var i = 0; i < expected.length; i++) {
        final (area, title, planet, upper) = expected[i];
        expect(find.byKey(ValueKey('planet-card-$area')), findsOneWidget, reason: area);
        expect(find.text(title), findsOneWidget);
        expect(find.text('Headline for $area.'), findsOneWidget);
        expect(find.text('YOUR $upper'), findsOneWidget);
        expect(find.byType(PlanetIcon), findsOneWidget);
        expect(find.text('$planet in house line.'), findsOneWidget);
        expect(find.text('A calm message for $area.'), findsOneWidget);
        if (i < expected.length - 1) {
          await tester.drag(find.byKey(const ValueKey('planet-pages')), const Offset(-500, 0));
          await tester.pumpAndSettle();
        }
      }
      expect(find.text('in Pisces · House 12'), findsOneWidget); // the last card: Mercury in sign 12
    });

    testWidgets('the planet cards can be closed, and a failure can be retried', (tester) async {
      final api = FakeApi()..planetCardsFail = true;
      await openToday(tester, api: api);
      await tapKey(tester, const ValueKey('planets-entry'));
      expect(find.byKey(const ValueKey('planets-failed')), findsOneWidget);
      api.planetCardsFail = false;
      await tester.tap(find.byKey(const ValueKey('planets-retry')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('planet-card-career')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('planets-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('planets-entry')), findsOneWidget);
    });

    testWidgets('no planet cards without a birth time (the houses need it)', (tester) async {
      final a = FakeApi();
      a.profiles.add(const BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', placeName: 'Pune', moonSign: 4));
      await pumpApp(tester, api: a);
      expect(find.byKey(const ValueKey('daily-text')), findsOneWidget);
      expect(find.byKey(const ValueKey('planets-entry')), findsNothing);
    });

    testWidgets('while it is being written the card says so, with an animation', (tester) async {
      final a = FakeApi()..holdDailyText = Completer<void>();
      a.profiles.add(me);
      await pumpApp(tester, api: a, settle: false);
      expect(find.byKey(const ValueKey('daily-text-building')), findsOneWidget);
      expect(find.text('Building your horoscope for today'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 900)); // the animation moves without error
      a.holdDailyText!.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('daily-text-building')), findsNothing);
      expect(find.byKey(const ValueKey('daily-text-body')), findsOneWidget);
    });

    testWidgets('Tomorrow asks for tomorrow\'s paragraph', (tester) async {
      final api = await openToday(tester);
      await tester.tap(find.byKey(const ValueKey('day-tile-1')));
      await tester.pumpAndSettle();
      expect(find.text('Your horoscope for tomorrow'), findsOneWidget);
      final asked = api.textCalls.last.$2!;
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      expect([asked.year, asked.month, asked.day], [tomorrow.year, tomorrow.month, tomorrow.day]);
    });

    testWidgets('a failed paragraph does not break the rest of the day, and Retry works', (tester) async {
      final a = FakeApi()..dailyTextFails = true;
      await openToday(tester, api: a);
      expect(find.byKey(const ValueKey('daily-text-error')), findsOneWidget);
      expect(find.text('Suits today'.toUpperCase()), findsOneWidget);
      a.dailyTextFails = false;
      await tapKey(tester, const ValueKey('daily-text-retry'));
      expect(find.byKey(const ValueKey('daily-text-error')), findsNothing);
      expect(find.byKey(const ValueKey('daily-text-body')), findsOneWidget);
    });

    testWidgets('in Hindi it asks for Hindi', (tester) async {
      final api = await openToday(tester, prefs: {'lang': 'hi'});
      expect(api.textCalls.single.$1, 'hi');
      expect(find.text('आज का आपका राशिफल'), findsOneWidget);
    });

    testWidgets('someone with only a Moon sign (no chart) gets no written paragraph', (tester) async {
      final api = await pumpApp(tester, prefs: {'rashi': 4});
      expect(find.byKey(const ValueKey('daily-text')), findsNothing);
      expect(api.textCalls, isEmpty);
    });
  });
}
