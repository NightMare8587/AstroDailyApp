import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/features/auth/birth_details_page.dart';
import 'package:astrodaily/features/me/city_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'setup_test.dart' show openSetup;

const _help = {
  'en': "Can't find it? Choose the nearest big city. Your result will be almost the same.",
  'hi': 'शहर नहीं मिला? सबसे नज़दीकी बड़ा शहर चुनें। नतीजा लगभग वही रहेगा।',
};
const _homeNone = {
  'en': 'No city found. Try another spelling, or the nearest big city.',
  'hi': 'कोई शहर नहीं मिला। दूसरी वर्तनी या पास का बड़ा शहर आज़माएँ।',
};
const _similar = {'en': 'Did you mean?', 'hi': 'क्या आप यह ढूँढ रहे हैं?'};

Finder k(String key) => find.byKey(ValueKey(key));

void main() {
  setUpAll(() async {
    // The app's own fonts: the test font is far wider, and what fits is part of the point here.
    for (final family in ['Manrope', 'NotoSansDevanagari']) {
      final loader = FontLoader(family);
      for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
        loader.addFont(rootBundle.load('assets/fonts/$family-$weight.ttf'));
      }
      await loader.load();
    }
  });

  Future<void> small(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
  }

  Future<void> search(WidgetTester tester, String field, String text) async {
    await tester.ensureVisible(k(field));
    await tester.enterText(k(field), text);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  /// The whole text is laid out inside the screen, with no line cut off.
  void fits(WidgetTester tester, String text) {
    expect(tester.takeException(), isNull);
    final box = tester.getRect(find.text(text));
    expect(box.left, greaterThanOrEqualTo(0));
    expect(box.right, lessThanOrEqualTo(320));
    expect(tester.renderObject<RenderBox>(find.text(text)).size.height, greaterThan(0));
  }

  for (final lang in ['en', 'hi']) {
    group(lang, () {
      Future<FakeApi> setup(WidgetTester tester) async {
        final api = FakeApi()..similarPlaces['Punne'] = [pune, punaura];
        await openSetup(tester,
            api: api,
            user: AppUser(id: 'u1', email: 'a@b.c', name: 'Asha Verma', language: lang, consentVersion: '2026-11'),
            prefs: {'lang': lang});
        await small(tester);
        return api;
      }

      Future<void> open(WidgetTester tester, Widget page) async {
        await pumpApp(tester, api: FakeApi()..similarPlaces['Punne'] = [pune, punaura], prefs: {'rashi': 4, 'lang': lang});
        tester.state<NavigatorState>(find.byType(Navigator).first).pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => page), (_) => false);
        await tester.pumpAndSettle();
        await small(tester);
      }

      testWidgets('birth details: no match says to choose the nearest big city', (tester) async {
        await setup(tester);
        await search(tester, 'setup-place', 'zzzz');
        expect(k('place-none'), findsOneWidget);
        expect(k('place-similar'), findsNothing);
        fits(tester, _help[lang]!);
      });

      testWidgets('birth details: similar names are offered, never picked', (tester) async {
        await setup(tester);
        await search(tester, 'setup-place', 'Punne');
        fits(tester, _similar[lang]!);
        expect(tester.getTopLeft(k('place-similar')).dy, lessThan(tester.getTopLeft(k('place-${pune.id}')).dy));
        expect(k('place-${punaura.id}'), findsOneWidget);
        expect(tester.widget<TextField>(k('setup-place')).controller!.text, 'Punne'); // nothing chosen yet
        await tester.ensureVisible(k('place-${pune.id}'));
        await tester.tap(k('place-${pune.id}'));
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(k('setup-place')).controller!.text, pune.label(lang));

        await search(tester, 'setup-place', 'pun'); // a normal match again
        expect(k('place-${pune.id}'), findsOneWidget);
        expect(k('place-similar'), findsNothing);
      });

      for (final other in [false, true]) {
        testWidgets('the birth place of ${other ? 'another person' : 'oneself'} has the same help', (tester) async {
          await open(tester, BirthDetailsPage(other: other));
          await tester.ensureVisible(k('birth-place'));
          await tester.tap(k('birth-place'));
          await tester.pumpAndSettle();
          await search(tester, 'city-search', 'zzzz');
          fits(tester, _help[lang]!);
          await search(tester, 'city-search', 'Punne');
          fits(tester, _similar[lang]!);
          expect(k('city-search'), findsOneWidget); // still open: nothing was picked
          await search(tester, 'city-search', 'pun');
          expect(k('city-similar'), findsNothing);
        });
      }

      testWidgets('the city someone lives in keeps its own message, with suggestions too', (tester) async {
        await open(tester, const CityPickerPage());
        await search(tester, 'city-search', 'zzzz');
        fits(tester, _homeNone[lang]!);
        expect(find.text(_help[lang]!), findsNothing);
        await search(tester, 'city-search', 'Punne');
        fits(tester, _similar[lang]!);
        expect(k('city-search'), findsOneWidget);
      });
    });
  }
}
