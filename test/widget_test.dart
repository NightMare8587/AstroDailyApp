import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:astrodaily/core/widget/planet_widget_card.dart';
import 'package:astrodaily/core/widget/widget_card.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'helpers.dart';
import 'screens_test.dart' show loadFonts;

const me = BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', birthTime: '07:45', placeName: 'Pune, Maharashtra', moonSign: 4);

DayCard card() => DayCard.fromJson(Map<String, dynamic>.from(fixtureJson())
  ..['subject'] = {'type': 'profile', 'rashi': 6, 'rashi_name': {'en': 'Virgo', 'hi': 'कन्या'}, 'profile_id': 'p1'});

void main() {
  group('what the widget shows', () {
    test('in English: the date, the sign, the score, the paragraph and the good time', () {
      final d = buildWidgetCardData(card: card(), paragraph: '  A steady day.  ', lang: 'en', now: DateTime.parse(card().date));
      expect(d.sign, 'Virgo');
      expect(d.score, card().score);
      expect(d.line, 'A steady day.');
      expect(d.outOf, 'OUT OF 5');
      expect(d.goodLabel, 'Good time');
      expect(d.goodRange, card().best.first.range);
      expect(d.isoDate, card().date);
      expect(d.dateText, isNotEmpty);
    });

    test('in Hindi the words are Hindi', () {
      final d = buildWidgetCardData(card: card(), paragraph: null, lang: 'hi');
      expect(d.sign, 'कन्या');
      expect(d.outOf, '5 में से');
      expect(d.goodLabel, 'शुभ समय');
    });

    test('until the paragraph arrives the first suggestion is the line', () {
      final c = card();
      final d = buildWidgetCardData(card: c, paragraph: null, lang: 'en');
      expect(d.line, c.dos.first.display);
      expect(buildWidgetCardData(card: c, paragraph: '   ', lang: 'en').line, c.dos.first.display);
    });

    test('the same content compares equal, a changed line does not', () {
      final a = buildWidgetCardData(card: card(), paragraph: 'One.', lang: 'en');
      expect(a, buildWidgetCardData(card: card(), paragraph: 'One.', lang: 'en'));
      expect(a == buildWidgetCardData(card: card(), paragraph: 'Two.', lang: 'en'), isFalse);
    });
  });

  group('the picture', () {
    testWidgets('is a real PNG, in English and Hindi, with and without a good time or a line', (tester) async {
      await tester.runAsync(() async {
        for (final lang in ['en', 'hi']) {
          final full = await renderWidgetCard(buildWidgetCardData(card: card(), paragraph: 'A steady day. Take one thing at a time.', lang: lang));
          expect(full.sublist(0, 8), [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]); // PNG signature
          expect(full.length, greaterThan(5000));
        }
        const bare = WidgetCardData(isoDate: '2026-11-28', weekday: 'Saturday', dateText: '28 Nov', sign: '', score: 0, outOf: 'out of 5', line: '', goodLabel: 'Good time', goodRange: null, lang: 'en');
        expect((await renderWidgetCard(bare)).length, greaterThan(1000));
      });
    });

    testWidgets('a planet card is a real PNG, in English and Hindi, for every area', (tester) async {
      await tester.runAsync(() async {
        final j = jsonDecode(File('test/fixtures/planets.json').readAsStringSync()) as Map<String, dynamic>;
        for (final lang in ['en', 'hi']) {
          final cards = planetWidgetCardsFromServer(j, lang);
          expect(cards, hasLength(5));
          for (final c in cards) {
            final png = await renderPlanetWidgetCard(c);
            expect(png.sublist(0, 8), [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
            expect(png.length, greaterThan(5000));
          }
        }
      });
    });

    test('a planet card in words: the area title, the placement and the score', () {
      final j = jsonDecode(File('test/fixtures/planets.json').readAsStringSync()) as Map<String, dynamic>;
      final c = planetWidgetCardsFromServer(j, 'en').last; // mind: Mercury in sign 12, house 12
      expect(c.areaTitle, 'MIND AND LEARNING');
      expect(c.placed, 'Mercury · in Pisces · House 12');
      expect(c.score, '4 out of 5');
      expect(planetWidgetCardsFromServer(j, 'hi').last.score, '5 में से 4');
    });

    testWidgets('screenshot of a planet card', skip: Platform.environment['SCREENSHOTS'] != '1', (tester) async {
      await tester.runAsync(() async {
        await loadFonts();
        await initializeDateFormatting();
        // The test engine has no serif: borrow one from the Mac so the picture shows real letters.
        final serif = FontLoader('serif')..addFont(Future.value(ByteData.sublistView(File('/System/Library/Fonts/Supplemental/Georgia.ttf').readAsBytesSync())));
        await serif.load();
        final j = jsonDecode(File('test/fixtures/planets.json').readAsStringSync()) as Map<String, dynamic>;
        for (final lang in ['en', 'hi']) {
          final c = planetWidgetCardsFromServer(j, lang)[3];
          final sample = PlanetWidgetCard(
            area: c.area,
            areaTitle: c.areaTitle,
            planet: c.planet,
            headline: lang == 'en' ? 'Your energy moves like the tide.' : 'आपकी ऊर्जा लहरों की तरह चलती है।',
            placed: c.placed,
            message: lang == 'en' ? 'Go gently today and take a short walk by the water or in the open air.' : 'आज धीरे चलें और थोड़ी देर खुली हवा में टहलें।',
            score: c.score,
          );
          File('test/screens/planet_widget_card_$lang.png').writeAsBytesSync(await renderPlanetWidgetCard(sample));
        }
      });
    });

    testWidgets('screenshot of the card', skip: Platform.environment['SCREENSHOTS'] != '1', (tester) async {
      await tester.runAsync(() async {
        await loadFonts();
        await initializeDateFormatting();
        for (final lang in ['en', 'hi']) {
          final png = await renderWidgetCard(buildWidgetCardData(card: card(), paragraph: lang == 'en' ? 'Today brings a steady flow. Career and relationships stand out, so use the supportive window to get important things done.' : 'आज का दिन स्थिर रहेगा। करियर और रिश्ते आगे रहेंगे, इसलिए ज़रूरी काम शुभ समय में निपटा लें।', lang: lang));
          File('test/screens/widget_card_$lang.png').writeAsBytesSync(png);
        }
      });
    });
  });

  group('keeping the widget in step', () {
    Future<(FakeApi, FakeWidgetBridge)> open(WidgetTester tester, {Map<String, Object> prefs = const {}, FakeApi? api, bool profile = true}) async {
      final a = api ?? FakeApi();
      if (profile) a.profiles.add(me);
      final bridge = FakeWidgetBridge();
      await pumpApp(tester, api: a, prefs: prefs, overrides: [widgetBridgeProvider.overrideWithValue(bridge)]);
      return (a, bridge);
    }

    testWidgets('today\'s card and its paragraph reach the widget', (tester) async {
      final (_, bridge) = await open(tester);
      expect(bridge.updates, isNotEmpty);
      final last = bridge.updates.last;
      expect(last.line, 'A steady day. Take one thing at a time.'); // the paragraph, not just a suggestion
      expect(last.sign, isNotEmpty);
      expect(last.isoDate, card().date);
    });

    testWidgets('the first update is not held up waiting for the paragraph', (tester) async {
      final api = FakeApi()..holdDailyText = Completer<void>();
      api.profiles.add(me);
      final bridge = FakeWidgetBridge();
      await pumpApp(tester, api: api, settle: false, overrides: [widgetBridgeProvider.overrideWithValue(bridge)]);
      expect(bridge.updates, isNotEmpty);
      expect(bridge.updates.first.line, card().dos.first.display);
      api.holdDailyText!.complete();
      await tester.pumpAndSettle();
      expect(bridge.updates.last.line, 'A steady day. Take one thing at a time.');
    });

    testWidgets('the planet widget gets the five cards, but only when one is on the home screen', (tester) async {
      final (api, bridge) = await open(tester); // none on the home screen
      expect(bridge.planetUpdates, isEmpty);
      expect(api.planetCardCalls, isEmpty); // and nothing was asked of the server for it
    });

    testWidgets('with a planet widget on the home screen its five cards are fetched and handed over', (tester) async {
      final api = FakeApi()..profiles.add(me);
      final bridge = FakeWidgetBridge()..planetWidget = true;
      await pumpApp(tester, api: api, overrides: [widgetBridgeProvider.overrideWithValue(bridge)]);
      expect(bridge.planetUpdates, hasLength(1));
      final (cards, iso, lang) = bridge.planetUpdates.single;
      expect(cards, hasLength(5));
      expect(iso, card().date);
      expect(lang, 'en');
      expect(api.planetCardCalls.single.$2, isNull); // today
    });

    testWidgets('a planet widget that cannot be filled does not break the app', (tester) async {
      final api = FakeApi()..profiles.add(me)..planetCardsFail = true;
      final bridge = FakeWidgetBridge()..planetWidget = true;
      await pumpApp(tester, api: api, overrides: [widgetBridgeProvider.overrideWithValue(bridge)]);
      expect(tester.takeException(), isNull);
      expect(bridge.planetUpdates, isEmpty);
      expect(bridge.updates, isNotEmpty); // the day widget was still drawn
    });

    testWidgets('tomorrow is never sent to the widget', (tester) async {
      final (_, bridge) = await open(tester);
      final before = bridge.updates.length;
      await tester.tap(find.byKey(const ValueKey('day-tile-1')));
      await tester.pumpAndSettle();
      expect(bridge.updates.length, before);
    });

    testWidgets('someone with only a Moon sign (no chart) gets nothing on the widget', (tester) async {
      final (_, bridge) = await open(tester, prefs: {'rashi': 4}, profile: false);
      expect(bridge.updates, isEmpty);
    });

    testWidgets('where there is no widget (the default off Android) nothing happens and nothing breaks', (tester) async {
      await pumpApp(tester, api: FakeApi()..profiles.add(me));
      expect(tester.takeException(), isNull);
    });
  });

  group('adding the widget from the Me tab', () {
    Future<FakeWidgetPinner> openMe(WidgetTester tester, {bool supported = true, bool withPinner = true}) async {
      final pinner = FakeWidgetPinner(supported: supported);
      await pumpApp(tester, api: FakeApi()..profiles.add(me), overrides: [if (withPinner) widgetPinnerProvider.overrideWithValue(pinner)]);
      await tester.tap(find.byKey(const ValueKey('tab-4')));
      await tester.pumpAndSettle();
      return pinner;
    }

    Future<void> addFromSheet(WidgetTester tester) async {
      await tapKey(tester, const ValueKey('me-add-widget'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('widget-add')));
      await tester.pumpAndSettle();
    }

    testWidgets('the row opens the sheet, which asks Android to add it and closes when the system takes over', (tester) async {
      final pinner = await openMe(tester);
      expect(find.text('Home-screen widget'), findsOneWidget);
      await addFromSheet(tester);
      expect(pinner.asked, ['colour']);
      expect(find.text('Your day on your home screen'), findsNothing);
      expect(find.byKey(const ValueKey('widget-manual')), findsNothing);
    });

    testWidgets('on a phone whose launcher cannot be asked it says how to add it by hand', (tester) async {
      final pinner = await openMe(tester, supported: false);
      await addFromSheet(tester);
      expect(pinner.requests, 1);
      expect(find.byKey(const ValueKey('widget-manual')), findsOneWidget);
      expect(find.textContaining('Widgets'), findsOneWidget);
    });

    testWidgets('where there is no widget (not Android) the row is not shown', (tester) async {
      await openMe(tester, withPinner: false);
      expect(find.byKey(const ValueKey('me-add-widget')), findsNothing);
    });

    testWidgets('in Hindi', (tester) async {
      final pinner = FakeWidgetPinner(supported: false);
      await pumpApp(tester, api: FakeApi()..profiles.add(me), prefs: {'lang': 'hi'}, overrides: [widgetPinnerProvider.overrideWithValue(pinner)]);
      await tester.tap(find.byKey(const ValueKey('tab-4')));
      await tester.pumpAndSettle();
      expect(find.text('होम-स्क्रीन विजेट'), findsOneWidget);
      await addFromSheet(tester);
      expect(find.textContaining('विजेट चुनें'), findsOneWidget);
    });
  });
}
