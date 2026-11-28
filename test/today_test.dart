import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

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
    expect(find.text('Cancer'), findsOneWidget);
    expect(find.text('Career'), findsOneWidget);
    expect(find.text('Suits today'.toUpperCase()), findsOneWidget);
    final c = fixtureCard();
    expect(find.text(c.dos.first.display), findsOneWidget);
    expect(find.text(c.best.first.range), findsOneWidget);
    expect(find.textContaining('For reflection only'), findsOneWidget);
  });

  testWidgets('the good time and the go-easy time come right after the scores, before the long text', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4});
    final c = fixtureCard();
    final lastBar = tester.getBottomLeft(find.text('Mind and learning')).dy;
    final good = tester.getTopLeft(find.text('Good time')).dy;
    final easy = tester.getTopLeft(find.text('Go easy')).dy;
    final suits = tester.getTopLeft(find.text('Suits today'.toUpperCase())).dy;
    final goEasyOn = tester.getTopLeft(find.text('Go easy on'.toUpperCase())).dy;
    expect(good, greaterThan(lastBar)); // under the area scores
    expect(good, lessThan(suits));
    expect(easy, lessThan(goEasyOn));
    expect(good, easy); // side by side
    expect(find.text(c.best.first.range), findsOneWidget);
  });

  testWidgets('a personal card is titled with the Moon sign, not "Your day"', (tester) async {
    final api = FakeApi()..profiles.add(const BirthProfile(id: 'p1', label: 'Me', birthDate: '1990-05-15', birthTime: '10:00', placeName: 'Pune', moonSign: 8));
    await pumpApp(tester, api: api);
    expect(find.byKey(const ValueKey('personal-tag')), findsOneWidget);
    expect(find.text('Scorpio'), findsOneWidget);
    expect(find.text('Your day'), findsNothing);
  });

  testWidgets('in Hindi the personal card shows the Moon sign in Hindi', (tester) async {
    final api = FakeApi()..profiles.add(const BirthProfile(id: 'p1', label: 'Me', birthDate: '1990-05-15', birthTime: '10:00', placeName: 'Pune', moonSign: 8));
    await pumpApp(tester, api: api, prefs: {'lang': 'hi'});
    expect(find.text('वृश्चिक'), findsOneWidget);
  });

  testWidgets('a saved Moon sign loads straight away', (tester) async {
    final api = await pumpApp(tester, prefs: {'rashi': 9});
    expect(api.calls.single.rashi, 9);
    expect(find.text('Sagittarius'), findsOneWidget);
  });

  testWidgets('Tomorrow asks the server for the next date', (tester) async {
    final api = await pumpApp(tester, prefs: {'rashi': 4});
    await tester.tap(find.text('Tomorrow'));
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
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not load today'), findsNothing);
    expect(find.text('Cancer'), findsOneWidget);
  });

  testWidgets('Hindi: labels switch and the server is asked for Hindi', (tester) async {
    final api = await pumpApp(tester, prefs: {'rashi': 4, 'lang': 'hi'});
    expect(api.calls.single.lang, 'hi');
    expect(find.text('कर्क'), findsOneWidget); // Moon sign in Hindi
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
}
