import 'dart:convert';
import 'dart:io';

import 'package:astrodaily/core/api/kundli.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/theme/planet_icon.dart';
import 'package:astrodaily/features/ask/ask_screen.dart';
import 'package:astrodaily/features/chart/chart_diagram.dart';
import 'package:astrodaily/features/chart/dasha_page.dart';
import 'package:astrodaily/features/chart/meaning_page.dart' show StrengthDots;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// The sample chart: Asha, 14 Aug 1996, 07:45, Pune (a real answer from the server). Lagna Leo; Sun and Moon in Cancer
/// in the 12th house; running periods Venus / Mercury / Moon.
Kundli sample() => Kundli.fromJson(
      jsonDecode(File('test/fixtures/kundli.json').readAsStringSync())
          as Map<String, dynamic>,
    );

const profile = BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', birthTime: '07:45', placeName: 'Pune, Maharashtra', moonSign: 4, nakshatra: 9, pada: 3);

Finder k(String key) => find.byKey(ValueKey(key));

Future<FakeApi> openChart(WidgetTester tester, {BirthProfile p = profile, Map<String, Object> prefs = const {}, FakeApi? api}) async {
  final a = api ?? FakeApi();
  a.profiles.add(p);
  await pumpApp(tester, api: a, prefs: prefs);
  await tester.tap(k('tab-1'));
  await tester.pumpAndSettle();
  return a;
}

void main() {
  group('reading the chart', () {
    test('lagna, planets and periods come through', () {
      final c = sample();
      expect(c.lagna.sign.number, 5);
      expect(c.lagna.sign.name.en, 'Leo');
      expect(c.planets, hasLength(9));
      final moon = c.planet('Moon');
      expect((moon.sign.number, moon.house, moon.nakshatra.name.en, moon.pada, moon.dignity), (4, 12, 'Ashlesha', 3, 'own'));
      expect(c.planet('Saturn').retrograde, isTrue);
      expect(c.dasha.mahadashas, hasLength(9));
      expect(c.dasha.mahadasha!.lord.en, 'Venus');
      expect(c.dasha.antardasha!.lord.en, 'Mercury');
    });

    test('a period\'s days are the days in the birth place, whatever zone the phone is in', () {
      final p = sample().dasha.antardasha!;
      expect((p.end.year, p.end.month, p.end.day), (2028, 5, 21));
      expect(p.end.isUtc, isTrue);
    });

    test('elements: fire, earth, air, water, round again', () {
      expect([for (var s = 1; s <= 12; s++) elementOf(s)], [0, 1, 2, 3, 0, 1, 2, 3, 0, 1, 2, 3]);
    });

    test('a chart with no running period (a date outside the 120 years) still reads', () {
      final j = jsonDecode(File('test/fixtures/kundli.json').readAsStringSync()) as Map<String, dynamic>;
      (j['dasha'] as Map<String, dynamic>)['current'] = null;
      final c = Kundli.fromJson(j);
      expect(c.dasha.mahadasha, isNull);
      expect(c.dasha.mahadashas, hasLength(9));
    });
  });

  group('the diagrams', () {
    test('house 1 is the lagna sign and the signs run on in order', () {
      expect([for (var h = 1; h <= 12; h++) signInHouse(5, h)], [5, 6, 7, 8, 9, 10, 11, 12, 1, 2, 3, 4]);
      expect(signInHouse(12, 2), 1);
    });

    test('planets are listed under their house and their sign', () {
      final byHouse = labelsByHouse(sample(), 'en');
      expect(byHouse[12], ['Su', 'Mo']);
      expect(byHouse[1], ['Me']);
      expect(byHouse[8], ['Sa(R)', 'Ke(R)']); // retrograde planets are marked
      final bySign = labelsBySign(sample(), 'en');
      expect(bySign[4], ['Su', 'Mo']);
      expect(bySign[3], ['Ma', 'Ve']);
      expect(bySign[9], ['Ju(R)']);
      expect(labelsByHouse(sample(), 'hi')[12], ['सू', 'चं']);
    });

    test('the Navamsa chart uses the Navamsa signs and its own Lagna (Virgo here), not the birth chart', () {
      final byHouse = labelsByHouse(sample(), 'en', 'navamsa');
      expect(byHouse[7], ['Su', 'Ma']); // Pisces is the 7th sign from Virgo
      expect(byHouse[6], ['Mo']);
      expect(byHouse[3], ['Me', 'Ke(R)']);
      expect(byHouse[12], ['Ju(R)']);
      expect(byHouse[1], isNull);
      final bySign = labelsBySign(sample(), 'en', 'navamsa');
      expect(bySign[12], ['Su', 'Ma']);
      expect(bySign[8], ['Me', 'Ke(R)']);
      expect(bySign[2], ['Ra(R)']);
      expect(labelsByHouse(sample(), 'en'), isNot(byHouse)); // the birth chart is unchanged
      expect(labelsByHouse(sample(), 'en')[12], ['Su', 'Mo']);
      for (final m in [byHouse, bySign]) {
        expect(m.values.expand((e) => e).length, 9);
      }
    });

    test('the Moon chart counts from the Moon sign; D7 and D10 use their own signs and Lagna', () {
      // Moon in Cancer: house 1 is Cancer, so the Sun (also Cancer) is in house 1, Mars and Venus (Gemini) in house 12.
      final moon = labelsByHouse(sample(), 'en', 'moon');
      expect(moon[1], ['Su', 'Mo']);
      expect(moon[12], ['Ma', 'Ve']);
      expect(moon[9], ['Sa(R)', 'Ke(R)']);
      expect(lagnaOf(sample(), 'moon'), 4);
      final d7 = labelsByHouse(sample(), 'en', 'saptamsa');
      expect(lagnaOf(sample(), 'saptamsa'), 9);
      expect(d7[1], ['Sa(R)', 'Ke(R)']);
      expect(d7[7], ['Mo', 'Ra(R)']);
      final d10 = labelsByHouse(sample(), 'en', 'dashamsa');
      expect(lagnaOf(sample(), 'dashamsa'), 10);
      expect(d10[12], ['Su', 'Ma']);
      expect(d10[3], ['Me', 'Sa(R)']);
      expect(d10[10], ['Ve', 'Ra(R)']);
      expect(d10[4], ['Ju(R)', 'Ke(R)']);
      for (final c in chartKinds) {
        expect(labelsByHouse(sample(), 'en', c).values.expand((e) => e).length, 9, reason: c);
        expect(labelsBySign(sample(), 'en', c).values.expand((e) => e).length, 9, reason: c);
      }
    });

    test('every planet is drawn exactly once, in both styles', () {
      for (final m in [labelsByHouse(sample(), 'en'), labelsBySign(sample(), 'en')]) {
        expect(m.values.expand((e) => e).length, 9);
      }
    });

    test('the South Indian square has all twelve signs in twelve different cells', () {
      expect(southCells.keys.toSet(), {for (var i = 1; i <= 12; i++) i});
      expect(southCells.values.toSet(), hasLength(12));
      expect(southCells[12], (0, 0)); // Pisces top left
      expect(southCells[1], (0, 1)); // then Aries
      expect(southCells[9], (3, 0)); // Sagittarius bottom left
    });
  });

  group('the Chart tab', () {
    testWidgets('shows who it is, the lagna wheel and the core cards', (tester) async {
      final api = await openChart(tester);
      expect(api.kundliCalls, ['p1']);
      expect(find.text('Asha'), findsOneWidget);
      expect(find.text('14 Aug 1996 · 7:45 AM · Pune'), findsOneWidget);
      expect(find.text('Lagna · Leo'), findsOneWidget);
      // the four labels around the wheel
      expect(find.descendant(of: k('wheel-moon'), matching: find.text('Cancer')), findsOneWidget);
      expect(find.descendant(of: k('wheel-sun'), matching: find.text('Cancer')), findsOneWidget);
      expect(find.descendant(of: k('wheel-star'), matching: find.text('Ashlesha')), findsOneWidget);
      expect(find.descendant(of: k('wheel-element'), matching: find.text('Fire')), findsOneWidget); // Leo is a fire sign
      // the core cards
      expect(find.text('Sun in Cancer'), findsOneWidget);
      expect(find.text('Moon in Cancer'), findsOneWidget);
      expect(find.text('Lagna in Leo'), findsOneWidget);
      expect(find.text('Rest and spending'), findsNWidgets(2));
      expect(find.text('You'), findsOneWidget);
      expect(find.text('Ego, life purpose'), findsOneWidget);
      expect(find.text('Emotional needs'), findsOneWidget);
      expect(find.text('Appearance'), findsOneWidget);
    });

    testWidgets('the switch moves between Core, Planets and Dasha, one at a time', (tester) async {
      await openChart(tester);
      expect(k('core-sun'), findsOneWidget);
      expect(k('planet-Sun'), findsNothing);
      await tester.tap(k('seg-planets'));
      await tester.pumpAndSettle();
      expect(k('core-sun'), findsNothing);
      expect(k('planet-Sun'), findsOneWidget);
      await tester.tap(k('seg-dasha'));
      await tester.pumpAndSettle();
      expect(k('planet-Sun'), findsNothing);
      expect(k('dasha-running'), findsOneWidget);
      await tester.tap(k('seg-core'));
      await tester.pumpAndSettle();
      expect(k('core-sun'), findsOneWidget);
    });

    testWidgets('Planets: sign, degree, birth star and pada, house, and the retro and own-sign tags', (tester) async {
      await openChart(tester);
      await tester.tap(k('seg-planets'));
      await tester.pumpAndSettle();
      for (final key in ['Sun', 'Moon', 'Mars', 'Mercury', 'Jupiter', 'Venus', 'Saturn', 'Rahu', 'Ketu']) {
        await tester.ensureVisible(k('planet-$key'));
        expect(k('planet-$key'), findsOneWidget, reason: key);
      }
      expect(find.descendant(of: k('planet-Moon'), matching: find.text('Cancer 25° · Ashlesha 3')), findsOneWidget);
      expect(find.descendant(of: k('planet-Moon'), matching: find.text('Own sign')), findsOneWidget);
      expect(find.descendant(of: k('planet-Jupiter'), matching: find.text('Retro')), findsOneWidget);
      expect(find.descendant(of: k('planet-Jupiter'), matching: find.text('Own sign')), findsOneWidget);
      expect(find.descendant(of: k('planet-Sun'), matching: find.text('Retro')), findsNothing);
      expect(find.descendant(of: k('planet-Saturn'), matching: find.text('Sudden change')), findsOneWidget);
    });

    testWidgets(
      'Dasha: the running period and any main period in the list both open their detail',
      (tester) async {
        await openChart(tester);
        await tester.tap(k('seg-dasha'));
        await tester.pumpAndSettle();
        final main = sample().dasha.mahadashas.firstWhere(
              (m) => m.start == sample().dasha.mahadasha!.start,
            );
        await tester.tap(k('dasha-open-running'));
        await tester.pumpAndSettle();
        expect(k('dasha-title'), findsOneWidget);
        expect(find.text('${main.lord.en} · Main period'), findsOneWidget);
        expect(
          find.descendant(
            of: k('dasha-meaning'),
            matching: find.text(main.meaning!.en),
          ),
          findsNothing,
        ); // the Text itself
        expect(find.text(main.meaning!.en), findsOneWidget);
        expect(main.subs, hasLength(9));
        for (final sub in main.subs) {
          await tester.scrollUntilVisible(k('dasha-sub-${sub.lord.en}'), 200);
          expect(
            find.descendant(
              of: k('dasha-sub-${sub.lord.en}'),
              matching: find.text(sub.meaning!.en),
            ),
            findsOneWidget,
            reason: sub.lord.en,
          );
        }
        await tester.pageBack();
        await tester.pumpAndSettle();
        final other = sample().dasha.mahadashas.firstWhere(
              (m) => m.start != sample().dasha.mahadasha!.start,
            );
        await tapKey(tester, ValueKey('dasha-${other.start.year}'));
        expect(find.text('${other.lord.en} · Main period'), findsOneWidget);
        expect(find.text(other.meaning!.en), findsOneWidget);
      },
    );

    testWidgets('Dasha: the detail in Hindi', (tester) async {
      await openChart(tester, prefs: {'lang': 'hi'});
      await tester.tap(k('seg-dasha'));
      await tester.pumpAndSettle();
      final main = sample().dasha.mahadashas.firstWhere(
            (m) => m.start == sample().dasha.mahadasha!.start,
          );
      await tester.tap(k('dasha-open-running'));
      await tester.pumpAndSettle();
      expect(find.text('${main.lord.hi} · महादशा'), findsOneWidget);
      expect(find.text(main.meaning!.hi), findsOneWidget);
      expect(find.text('उप-दशाएँ'), findsOneWidget);
    });

    testWidgets('Dasha: the three running periods with their end dates, and today marked in the list', (tester) async {
      await openChart(tester);
      await tester.tap(k('seg-dasha'));
      await tester.pumpAndSettle();
      expect(find.text('RUNNING PERIOD'), findsOneWidget);
      expect(find.descendant(of: k('dasha-running'), matching: find.text('until 21 Jul 2029')), findsOneWidget);
      expect(find.descendant(of: k('dasha-running'), matching: find.text('until 21 May 2028')), findsOneWidget);
      expect(find.descendant(of: k('dasha-running'), matching: find.text('until 21 Dec 2026')), findsOneWidget);
      expect(find.descendant(of: k('dasha-running'), matching: find.text('Venus')), findsOneWidget);
      await tester.ensureVisible(k('dasha-now'));
      expect(find.descendant(of: k('dasha-now'), matching: find.text('Venus')), findsOneWidget);
      expect(find.descendant(of: k('dasha-now'), matching: find.text('2009 – 2029')), findsOneWidget);
    });

    testWidgets('Chart scheme opens the diagram; North is the default and South is remembered', (tester) async {
      await openChart(tester);
      await tester.tap(k('chart-scheme'));
      await tester.pumpAndSettle();
      expect(find.text('Chart scheme'), findsWidgets);
      expect(k('diagram-north'), findsOneWidget);
      expect(k('diagram-south'), findsNothing);
      await tester.tap(k('scheme-south'));
      await tester.pumpAndSettle();
      expect(k('diagram-south'), findsOneWidget);
      expect(k('diagram-north'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(k('chart-scheme'));
      await tester.pumpAndSettle();
      expect(k('diagram-south'), findsOneWidget); // the choice was kept
    });

    testWidgets('Chart scheme explains the chart: a note, planet letters and the reading steps, per style', (tester) async {
      await openChart(tester);
      await tester.tap(k('chart-scheme'));
      await tester.pumpAndSettle();
      expect(find.textContaining('the houses stay fixed'), findsOneWidget);
      await tester.ensureVisible(k('scheme-guide'));
      await tester.tap(k('scheme-guide'));
      await tester.pumpAndSettle();
      expect(find.text('How to read your chart'), findsOneWidget);
      expect(find.textContaining('top diamond is house 1'), findsOneWidget);
      expect(k('scheme-tap-hint'), findsOneWidget);
      await tester.ensureVisible(k('scheme-south'));
      await tester.tap(k('scheme-south'));
      await tester.pumpAndSettle();
      expect(find.textContaining('the signs stay fixed'), findsOneWidget);
      await tester.ensureVisible(k('scheme-guide'));
      expect(find.textContaining('marked Asc is house 1'), findsOneWidget);
    });

    testWidgets('Chart scheme can switch to the Navamsa chart and back, in both styles', (tester) async {
      await openChart(tester);
      await tester.tap(k('chart-scheme'));
      await tester.pumpAndSettle();
      expect(k('navamsa-note'), findsNothing);
      await tapKey(tester, const ValueKey('chart-navamsa'));
      await tester.pumpAndSettle();
      expect(k('navamsa-note'), findsOneWidget);
      expect(find.textContaining('Navamsa (D9) splits'), findsOneWidget);
      expect(k('diagram-north'), findsOneWidget);
      await tester.tap(k('scheme-south'));
      await tester.pumpAndSettle();
      expect(k('diagram-south'), findsOneWidget);
      expect(k('navamsa-note'), findsOneWidget); // still the Navamsa
      await tapKey(tester, const ValueKey('chart-rashi'));
      await tester.pumpAndSettle();
      expect(k('navamsa-note'), findsNothing);
    });

    testWidgets('the Navamsa choice is remembered, and a saved one is used when the app starts', (tester) async {
      await openChart(tester);
      await tester.tap(k('chart-scheme'));
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('chart-navamsa'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(k('chart-scheme'));
      await tester.pumpAndSettle();
      expect(k('navamsa-note'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await openChart(tester, prefs: {'chart_kind': 'navamsa'});
      await tester.tap(k('chart-scheme'));
      await tester.pumpAndSettle();
      expect(k('navamsa-note'), findsOneWidget);
    });

    testWidgets(
      'Chart scheme: every other chart has a reading for each planet, the birth chart uses what it already has',
      (tester) async {
        final api = FakeApi();
        await openChart(tester, api: api);
        await tester.tap(k('chart-scheme'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          k('readings-title'),
          300,
          scrollable: find.byType(Scrollable).last,
        );
        expect(api.chartKindCalls, isEmpty); // the birth chart needs no request
        expect(k('reading-Sun'), findsOneWidget);
        await tester.ensureVisible(k('chart-navamsa'));
        await tapKey(tester, const ValueKey('chart-navamsa'));
        await tester.pumpAndSettle();
        expect(api.chartKindCalls.single, ('p1', 'navamsa'));
        await tester.scrollUntilVisible(
          k('reading-lagna'),
          300,
          scrollable: find.byType(Scrollable).last,
        ); // a divisional chart has its own Lagna reading
        final nav = jsonDecode(
          File('test/fixtures/chart_kinds.json').readAsStringSync(),
        )['navamsa'] as Map<String, dynamic>;
        final sun = (nav['planets'] as List)
            .firstWhere((p) => p['key'] == 'Sun') as Map<String, dynamic>;
        await tester.scrollUntilVisible(
          k('reading-Sun'),
          300,
          scrollable: find.byType(Scrollable).last,
        );
        expect(
          find.descendant(
            of: k('reading-Sun'),
            matching: find.text(sun['meaning']['in_house']['en'] as String),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: k('reading-Sun'),
            matching: find.textContaining('House ${sun['house']}'),
          ),
          findsOneWidget,
        );
        await tester.ensureVisible(k('chart-moon'));
        await tapKey(tester, const ValueKey('chart-moon'));
        await tester.pumpAndSettle();
        expect(api.chartKindCalls.last, ('p1', 'moon'));
        await tester.scrollUntilVisible(
          k('reading-Sun'),
          300,
          scrollable: find.byType(Scrollable).last,
        );
        expect(
          k('reading-lagna'),
          findsNothing,
        ); // the Moon chart has no Lagna reading
      },
    );

    testWidgets('Chart scheme offers the Moon chart, D7 and D10 with a note each', (tester) async {
      await openChart(tester);
      await tester.tap(k('chart-scheme'));
      await tester.pumpAndSettle();
      for (final (key, text) in [('moon', 'counts from your Moon sign'), ('saptamsa', 'D7 (Saptamsa)'), ('dashamsa', 'D10 (Dashamsa)')]) {
        await tapKey(tester, ValueKey('chart-$key'));
        await tester.pumpAndSettle();
        expect(k('$key-note'), findsOneWidget, reason: key);
        expect(find.textContaining(text), findsOneWidget, reason: key);
        expect(k('diagram-north'), findsOneWidget);
      }
      await tapKey(tester, const ValueKey('chart-rashi'));
      await tester.pumpAndSettle();
      expect(k('moon-note'), findsNothing);
    });

    testWidgets('the house 1 line says what house 1 is in each chart, in both styles', (tester) async {
      await openChart(tester);
      await tester.tap(k('chart-scheme'));
      await tester.pumpAndSettle();
      expect(find.textContaining('House 1, your Lagna'), findsOneWidget);
      await tapKey(tester, const ValueKey('chart-moon'));
      await tester.pumpAndSettle();
      expect(find.textContaining('House 1, your Moon sign'), findsOneWidget);
      await tester.ensureVisible(k('scheme-guide'));
      await tester.tap(k('scheme-guide'));
      await tester.pumpAndSettle();
      expect(find.textContaining('top diamond is house 1, your Moon sign'), findsOneWidget);
      await tester.ensureVisible(k('scheme-south'));
      await tester.tap(k('scheme-south'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Your Moon sign is the highlighted box'), findsOneWidget);
      expect(find.textContaining('Asc'), findsNothing);
      await tester.ensureVisible(k('chart-dashamsa'));
      await tapKey(tester, const ValueKey('chart-dashamsa'));
      await tester.pumpAndSettle();
      expect(find.textContaining("This chart's own Lagna sign is the box marked Asc"), findsOneWidget);
      await tester.ensureVisible(k('scheme-north'));
      await tester.tap(k('scheme-north'));
      await tester.pumpAndSettle();
      expect(find.textContaining("House 1, this chart's own Lagna"), findsOneWidget);
    });

    testWidgets('Planets: a strength guide on each row, and the planet page says how strong it is and what it looks at', (tester) async {
      await openChart(tester);
      await tester.tap(k('seg-planets'));
      await tester.pumpAndSettle();
      expect(find.byType(StrengthDots), findsNWidgets(9));
      await tapKey(tester, const ValueKey('planet-Jupiter'));
      final jup = sample().planet('Jupiter');
      expect(find.descendant(of: k('meaning-strength'), matching: find.text(jup.strength.name.en)), findsOneWidget);
      await tester.scrollUntilVisible(k('meaning-aspects'), 200);
      expect(find.descendant(of: k('meaning-aspects'), matching: find.textContaining('houses ${jup.aspects.houses.join(', ')}')), findsOneWidget);
    });

    testWidgets('Core: the yogas and doshas card opens what is present in the chart', (tester) async {
      final json = jsonDecode(File('test/fixtures/kundli.json').readAsStringSync()) as Map<String, dynamic>;
      json['yogas'] = [
        {'key': 'gajakesari', 'kind': 'yoga', 'name': {'en': 'Gajakesari yoga', 'hi': 'गजकेसरी योग'}, 'text': {'en': 'Jupiter stands in a pillar house from the Moon.', 'hi': 'गुरु चंद्र से केंद्र में है।'}, 'planets': ['Jupiter', 'Moon'], 'status': 'draft'},
        {'key': 'sade_sati', 'kind': 'phase', 'name': {'en': 'Sade Sati', 'hi': 'साढ़े साती'}, 'text': {'en': 'Saturn is now near your Moon sign.', 'hi': 'शनि अभी चंद्र राशि के पास है।'}, 'planets': ['Saturn', 'Moon'], 'status': 'draft'},
      ];
      await openChart(tester, api: FakeApi()..kundliJson = json);
      await tapKey(tester, const ValueKey('core-yogas'));
      expect(find.text('Gajakesari yoga'), findsOneWidget);
      expect(find.text('Jupiter stands in a pillar house from the Moon.'), findsOneWidget);
      expect(find.text('Phase'), findsOneWidget);
      expect(k('yogas-none'), findsNothing);
    });

    testWidgets('Core: with no yogas, empty state shows planet ring, Ask Dhruv about this chart (no send), Dasha link, stars to top, and weights', (tester) async {
      final api = await openChart(tester);
      await tapKey(tester, const ValueKey('core-yogas'));
      expect(k('yogas-none'), findsOneWidget);
      expect(tester.getTopLeft(k('sky')).dy, 0);
      expect(find.byType(PlanetIcon), findsNWidgets(7));
      expect(find.text('No major yogas or doshas'), findsOneWidget);
      expect(find.textContaining('appear in this chart'), findsOneWidget);

      // Weight audit: only empty-state title is w800.
      final texts = tester.widgetList<Text>(find.descendant(of: k('yogas-none'), matching: find.byType(Text)));
      expect(
        [for (final t in texts) if (t.style?.fontWeight == FontWeight.w800) t.data],
        ['No major yogas or doshas'],
      );
      expect(
        [for (final t in texts) if (t.style?.fontWeight == FontWeight.w700) t.data],
        isEmpty,
      );

      // "See dasha periods" opens DashaPeriodPage.
      await tapKey(tester, const ValueKey('yogas-see-dasha'));
      expect(find.byType(DashaPeriodPage), findsOneWidget);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();

      // "Ask Dhruv about this chart" opens Dhruv with source 'chart', no birth details, without sending.
      await tapKey(tester, const ValueKey('yogas-ask-chart'));
      expect(find.byType(AskScreen), findsOneWidget);
      expect(api.chatSent, isEmpty);
      final topic = await sendTopicStarter(tester, api);
      expect(topic.source, 'chart');
      expect(topic.note, isNot(contains('my chart')));
      expect(topic.note, isNot(contains('your chart')));
      for (final secret in ['1996-08-14', '07:45', 'Pune']) {
        expect(topic.note, isNot(contains(secret)));
      }
    });

    testWidgets('Core: Yogas empty state renders Hindi at 320 px and 200% text without overflow', (tester) async {
      await openChart(tester, prefs: {'lang': 'hi'});
      await tapKey(tester, const ValueKey('core-yogas'));
      expect(k('yogas-none'), findsOneWidget);

      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();

      expect(find.text('कोई प्रमुख योग या दोष नहीं'), findsOneWidget);
      expect(find.text('दशा अवधि देखें'), findsOneWidget);
      final pos = tester.state<ScrollableState>(find.byType(Scrollable).last).position;
      pos.jumpTo(pos.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'the soulmate card stands out with a rose-violet glow and a heart in both languages',
      (tester) async {
        for (final lang in ['en', 'hi']) {
          await openChart(tester, prefs: {'lang': lang});
          expect(k('core-love'), findsOneWidget);
          expect(
            find.descendant(
              of: k('core-love'),
              matching: find.byIcon(Icons.favorite_rounded),
            ),
            findsOneWidget,
          );
          expect(
            find.text(
              lang == 'hi' ? 'अपना जीवनसाथी खोजें' : 'Find your soulmate',
            ),
            findsOneWidget,
          );
          final ink = tester.widget<Ink>(
            find.ancestor(of: k('core-love'), matching: find.byType(Ink)).first,
          );
          final deco = ink.decoration! as BoxDecoration;
          final gradient = deco.gradient! as LinearGradient;
          expect(gradient.colors, hasLength(2));
          expect((deco.border! as Border).top.color.a, greaterThan(0));
          await tester.pumpWidget(const SizedBox());
        }
      },
    );

    testWidgets(
      'the soulmate card opens the love reading; a failure can be retried',
      (tester) async {
        final api = FakeApi()..loveFails = true;
        await openChart(tester, api: api);
        expect(find.text('Find your soulmate'), findsOneWidget);
        expect(find.text('Based on your chart'), findsOneWidget);
        await tester.tap(k('core-love'));
        await tester.pumpAndSettle();
        expect(k('love-failed'), findsOneWidget);
        api.loveFails = false;
        await tester.tap(k('love-retry'));
        await tester.pumpAndSettle();
        expect(
          find.text('You value loyalty and calm companionship.'),
          findsOneWidget,
        );
        expect(api.loveCalls, 2);
      },
    );

    testWidgets('the love page shows the chart facts as icons beside the paragraph', (tester) async {
      await openChart(tester);
      await tester.tap(k('core-love'));
      await tester.pumpAndSettle();
      expect(find.text('Scorpio Ascendant'), findsOneWidget);
      expect(find.descendant(of: k('love-7th'), matching: find.text('Taurus')), findsOneWidget);
      expect(find.descendant(of: k('love-7th'), matching: find.text('7th house')), findsOneWidget);
      expect(find.descendant(of: k('love-venus'), matching: find.byType(PlanetIcon)), findsOneWidget);
      expect(find.descendant(of: k('love-venus'), matching: find.text('Aries')), findsOneWidget);
      expect(find.descendant(of: k('love-navamsa'), matching: find.text('Virgo')), findsOneWidget);
      await tester.ensureVisible(k('love-text'));
      for (final p in ['Sun', 'Jupiter', 'Saturn']) {
        expect(find.descendant(of: k('love-in7th-$p'), matching: find.byType(PlanetIcon)), findsOneWidget, reason: p);
      }
      expect(find.text('You value loyalty and calm companionship.'), findsOneWidget);
    });

    testWidgets('the love page in Hindi', (tester) async {
      await openChart(tester, prefs: {'lang': 'hi'});
      await tester.tap(k('core-love'));
      await tester.pumpAndSettle();
      expect(find.text('वृश्चिक लग्न'), findsOneWidget);
      expect(find.descendant(of: k('love-7th'), matching: find.text('वृषभ')), findsOneWidget);
    });

    testWidgets('compatibility: pick a saved person and see the 36-point match with its eight parts', (tester) async {
      final api = FakeApi();
      api.profiles.add(const BirthProfile(id: 'p2', label: 'Riya', birthDate: '1992-11-03', birthTime: '06:15', placeName: 'Pune'));
      api.profiles.add(const BirthProfile(id: 'p3', label: 'Dad', birthDate: '1960-01-01', placeName: 'Pune'));
      await openChart(tester, api: api);
      await tester.tap(k('core-love'));
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('love-compat'));
      await tester.pumpAndSettle();
      expect(find.text('Riya'), findsOneWidget);
      expect(find.text('Needs birth time'), findsOneWidget); // Dad has no birth time: not tappable
      await tester.tap(k('match-person-p3'));
      await tester.pumpAndSettle();
      expect(api.matchCalls, isEmpty);
      await tester.tap(k('match-person-p2'));
      await tester.pumpAndSettle();
      expect(api.matchCalls, ['p2']);
      expect(find.text('28.5'), findsOneWidget);
      expect(find.text('of 36'), findsOneWidget);
      expect(k('match-band'), findsOneWidget);
      expect(find.text('You'), findsOneWidget);
      expect(find.text('Riya'), findsOneWidget);
      for (final (key, points) in [('varna', '1/1'), ('vashya', '1.5/2'), ('tara', '1.5/3'), ('yoni', '3/4'), ('graha_maitri', '0.5/5'), ('gana', '6/6'), ('bhakoot', '7/7'), ('nadi', '8/8')]) {
        expect(find.descendant(of: k('match-part-$key'), matching: find.text(points)), findsOneWidget, reason: key);
      }
    });

    testWidgets('compatibility: swap puts the other person first; the written summary comes with it and can be retried', (tester) async {
      final api = FakeApi();
      api.profiles.add(const BirthProfile(id: 'p2', label: 'Riya', birthDate: '1992-11-03', birthTime: '06:15', placeName: 'Pune'));
      await openChart(tester, api: api);
      await tester.tap(k('core-love'));
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('love-compat'));
      await tester.pumpAndSettle();
      await tester.tap(k('match-person-p2'));
      await tester.pumpAndSettle();
      expect(api.matchSwaps, [false]);
      expect(find.text('You fit easily in many ways.'), findsOneWidget);
      expect(api.summaryCalls, 1);
      await tester.tap(k('match-swap'));
      await tester.pumpAndSettle();
      expect(api.matchSwaps, [false, true]);
      expect(api.summaryCalls, 2); // the other way round is its own summary
      expect(find.text('You'), findsOneWidget);
      await tester.tap(k('match-swap'));
      await tester.pumpAndSettle();
      expect(api.summaryCalls, 3); // back to the first: asked again (the server has it saved and answers at once)
    });

    testWidgets('compatibility: a failed summary does not hide the score, and can be retried', (tester) async {
      final api = FakeApi()..summaryFails = true;
      api.profiles.add(const BirthProfile(id: 'p2', label: 'Riya', birthDate: '1992-11-03', birthTime: '06:15', placeName: 'Pune'));
      await openChart(tester, api: api);
      await tester.tap(k('core-love'));
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('love-compat'));
      await tester.pumpAndSettle();
      await tester.tap(k('match-person-p2'));
      await tester.pumpAndSettle();
      expect(find.text('28.5'), findsOneWidget);
      expect(k('summary-failed'), findsOneWidget);
      api.summaryFails = false;
      await tapKey(tester, const ValueKey('summary-retry'));
      await tester.pumpAndSettle();
      expect(k('summary-text'), findsOneWidget);
    });

    testWidgets('people: with more than one person the Chart tab can show anyone\'s chart, and the soulmate card stays yours', (tester) async {
      final api = FakeApi();
      api.profiles.add(const BirthProfile(id: 'p2', label: 'Riya', birthDate: '1992-11-03', birthTime: '06:15', placeName: 'Pune'));
      await openChart(tester, api: api);
      expect(k('chart-person-p1'), findsOneWidget);
      expect(k('chart-person-p2'), findsOneWidget);
      expect(k('core-love'), findsOneWidget);
      await tester.tap(k('chart-person-p2'));
      await tester.pumpAndSettle();
      expect(api.kundliCalls.last, 'p2');
      expect(find.text('Riya'), findsWidgets);
      expect(k('core-love'), findsNothing); // "your soulmate" is only for you
      expect(k('core-sun'), findsOneWidget);
      await tester.tap(k('chart-person-p1'));
      await tester.pumpAndSettle();
      expect(k('core-love'), findsOneWidget);
    });

    testWidgets('people: someone without a birth time shows the add-time page, and one person alone has no chooser', (tester) async {
      final api = FakeApi();
      api.profiles.add(const BirthProfile(id: 'p3', label: 'Dad', birthDate: '1960-01-01', placeName: 'Pune', moonSign: 10));
      await openChart(tester, api: api);
      await tester.tap(k('chart-person-p3'));
      await tester.pumpAndSettle();
      expect(k('chart-needs-time'), findsOneWidget);
      expect(k('chart-person-p1'), findsOneWidget); // and you can go back
      final solo = FakeApi();
      await openChart(tester, api: solo);
      expect(find.byKey(const ValueKey('chart-person-p1')), findsNothing);
    });

    testWidgets('compatibility: a failed match can be retried', (tester) async {
      final api = FakeApi()..matchFails = true;
      api.profiles.add(const BirthProfile(id: 'p2', label: 'Riya', birthDate: '1992-11-03', birthTime: '06:15', placeName: 'Pune'));
      await openChart(tester, api: api);
      await tester.tap(k('core-love'));
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('love-compat'));
      await tester.pumpAndSettle();
      await tester.tap(k('match-person-p2'));
      await tester.pumpAndSettle();
      expect(k('match-failed'), findsOneWidget);
      api.matchFails = false;
      await tester.tap(k('match-retry'));
      await tester.pumpAndSettle();
      expect(find.text('28.5'), findsOneWidget);
    });

    testWidgets('compatibility: add a new person, then see their match', (tester) async {
      final api = FakeApi();
      await openChart(tester, api: api);
      await tester.tap(k('core-love'));
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('love-compat'));
      await tester.pumpAndSettle();
      await tester.tap(k('match-add'));
      await tester.pumpAndSettle();
      await tester.tap(k('birth-save')); // nothing filled in
      await tester.pumpAndSettle();
      expect(find.text('Enter a name.'), findsOneWidget);
      await tester.enterText(k('person-name'), 'Me');
      await tester.tap(k('birth-save'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a name other than Me.'), findsOneWidget);
      await tester.enterText(k('person-name'), 'Riya');
      for (final key in ['birth-date', 'birth-time']) {
        await tester.tap(k(key));
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
      }
      await tester.tap(k('birth-place'));
      await tester.pumpAndSettle();
      await tester.enterText(k('city-search'), 'pun');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('city-${pune.id}')));
      await tester.pumpAndSettle();
      await tester.tap(k('birth-save'));
      await tester.pumpAndSettle();
      expect(api.lastCreate!['label'], 'Riya');
      expect(api.matchCalls, hasLength(1)); // straight to the result
      expect(find.text('28.5'), findsOneWidget);
    });

    testWidgets('a saved South choice is used when the app starts', (tester) async {
      await openChart(tester, prefs: {'chart_style': 'south'});
      await tester.tap(k('chart-scheme'));
      await tester.pumpAndSettle();
      expect(k('diagram-south'), findsOneWidget);
    });

    testWidgets('in Hindi the names, labels and dates are in Hindi', (tester) async {
      await openChart(tester, prefs: {'lang': 'hi'});
      expect(find.text('सिंह में लग्न'), findsOneWidget);
      expect(find.text('कर्क में सूर्य'), findsOneWidget);
      expect(find.text('कर्क में चंद्र'), findsOneWidget);
      expect(find.text('आराम और खर्च'), findsNWidgets(2));
      expect(find.text('जन्म नक्षत्र'), findsOneWidget);
      expect(find.descendant(of: k('wheel-element'), matching: find.text('अग्नि')), findsOneWidget);
      await tester.tap(k('seg-dasha'));
      await tester.pumpAndSettle();
      expect(find.text('चल रही दशा'.toUpperCase()), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a failed load says so and Retry asks again', (tester) async {
      final api = FakeApi()..kundliFails = true;
      await openChart(tester, api: api);
      expect(k('chart-error'), findsOneWidget);
      api.kundliFails = false;
      await tester.tap(k('chart-retry'));
      await tester.pumpAndSettle();
      expect(k('chart-error'), findsNothing);
      expect(k('core-sun'), findsOneWidget);
    });

    testWidgets('without a birth time there is no chart request: only the Moon sign and what is missing', (tester) async {
      final api = await openChart(tester, p: const BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', placeName: 'Pune, Maharashtra', moonSign: 4));
      expect(api.kundliCalls, isEmpty);
      expect(find.text('YOUR MOON SIGN'), findsOneWidget);
      expect(find.descendant(of: k('chart-moon-only'), matching: find.text('Cancer')), findsOneWidget);
      expect(find.text('The full chart needs your birth time'), findsOneWidget);
      expect(find.text('14 Aug 1996 · Pune'), findsOneWidget);
      expect(k('chart-scheme'), findsNothing);
    });

    testWidgets('tapping a core card opens the text the server sent: the body, its sign and its house', (tester) async {
      await openChart(tester);
      await tapKey(tester, const ValueKey('core-moon')); // the chat bar now sits above the tabs, so scroll the card clear of it
      expect(find.byKey(const ValueKey('meaning-title')), findsOneWidget);
      final moon = sample().planet('Moon').meaning!;
      expect(find.descendant(of: k('meaning-body'), matching: find.text(moon.about.en)), findsOneWidget);
      expect(find.descendant(of: k('meaning-sign'), matching: find.text(moon.inSign.en)), findsOneWidget);
      await tester.scrollUntilVisible(k('meaning-house'), 200);
      expect(find.descendant(of: k('meaning-house'), matching: find.text(moon.inHouse!.en)), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('core-lagna'));
      await tester.pumpAndSettle();
      final lagna = sample().lagna.meaning!;
      expect(find.descendant(of: k('meaning-body'), matching: find.text(lagna.about.en)), findsOneWidget);
      expect(find.descendant(of: k('meaning-sign'), matching: find.text(lagna.inSign.en)), findsOneWidget);
      expect(k('meaning-house'), findsNothing); // the Lagna is the first house itself
    });

    testWidgets('every planet and the Lagna draw an icon, and an unknown name draws a plain one without error', (tester) async {
      await tester.pumpWidget(MaterialApp(home: Wrap(children: [
        for (final n in ['Sun', 'Moon', 'Mars', 'Mercury', 'Jupiter', 'Venus', 'Saturn', 'Rahu', 'Ketu', 'Lagna', 'Pluto']) PlanetIcon(n, size: 48),
      ])));
      expect(find.byType(PlanetIcon), findsNWidgets(11));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the core cards and every planet row have an icon', (tester) async {
      await openChart(tester);
      expect(find.descendant(of: k('core-sun'), matching: find.byType(PlanetIcon)), findsOneWidget);
      expect(find.descendant(of: k('core-lagna'), matching: find.byType(PlanetIcon)), findsOneWidget);
      await tester.tap(k('seg-planets'));
      await tester.pumpAndSettle();
      for (final key in ['Sun', 'Moon', 'Mars', 'Mercury', 'Jupiter', 'Venus', 'Saturn', 'Rahu', 'Ketu']) {
        expect(find.descendant(of: k('planet-$key'), matching: find.byType(PlanetIcon)), findsOneWidget, reason: key);
      }
    });

    testWidgets('every planet row opens its own text', (tester) async {
      await openChart(tester);
      await tester.tap(k('seg-planets'));
      await tester.pumpAndSettle();
      for (final key in ['Mars', 'Rahu']) {
        await tapKey(tester, ValueKey('planet-$key'));
        final m = sample().planet(key).meaning!;
        expect(find.descendant(of: k('meaning-body'), matching: find.text(m.about.en)), findsOneWidget);
        await tester.scrollUntilVisible(k('meaning-house'), 200);
        expect(find.descendant(of: k('meaning-house'), matching: find.text(m.inHouse!.en)), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('in Hindi the Hindi text is shown', (tester) async {
      await openChart(tester, prefs: {'lang': 'hi'});
      await tester.tap(k('seg-planets'));
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('planet-Venus'));
      expect(find.text(sample().planet('Venus').meaning!.about.hi), findsOneWidget);
    });

    testWidgets('a planet the server sent no text for is only facts: no arrow, nothing opens', (tester) async {
      final json = jsonDecode(File('test/fixtures/kundli.json').readAsStringSync()) as Map<String, dynamic>;
      for (final p in json['planets'] as List) {
        (p as Map<String, dynamic>)['meaning'] = null;
      }
      (json['lagna'] as Map<String, dynamic>)['meaning'] = null;
      final api = FakeApi()..kundliJson = json;
      await openChart(tester, api: api);
      for (final c in ['core-sun', 'core-moon', 'core-lagna']) {
        expect(find.descendant(of: k(c), matching: find.byIcon(Icons.chevron_right_rounded)), findsNothing, reason: c);
      }
      await tester.tap(k('core-sun'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('meaning-title')), findsNothing);
      await tester.tap(k('seg-planets'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
      await tester.tap(k('planet-Mars'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('meaning-title')), findsNothing);
    });

    testWidgets('Add birth time: a time-only page saves into the same profile and the chart then loads', (tester) async {
      final api = await openChart(tester, p: const BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', placeName: 'Pune, Maharashtra', moonSign: 4));
      await tapKey(tester, const ValueKey('chart-add-time'));
      await tester.pumpAndSettle();
      // nothing to save until a valid time is typed
      await tester.tap(k('time-save'));
      await tester.pump();
      expect(api.lastSetTime, isNull);
      await tester.enterText(k('time-only'), '0745');
      await tester.pump();
      await tester.tap(k('time-save'));
      await tester.pumpAndSettle();
      expect(api.lastSetTime, {'id': 'p1', 'time': '07:45'});
      expect(api.profiles, hasLength(1));
      expect(k('chart-needs-time'), findsNothing);
      expect(k('core-sun'), findsOneWidget);
    });

    testWidgets('Add birth time: a failed save keeps the page open and says so', (tester) async {
      final api = await openChart(tester, p: const BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', placeName: 'Pune, Maharashtra', moonSign: 4));
      api.timeFails = true;
      await tapKey(tester, const ValueKey('chart-add-time'));
      await tester.pumpAndSettle();
      await tester.enterText(k('time-only'), '0745');
      await tester.pump();
      await tester.tap(k('time-save'));
      await tester.pumpAndSettle();
      expect(k('time-failed'), findsOneWidget);
      expect(k('time-save'), findsOneWidget);
    });

    testWidgets('the person\'s own profile is used, not a family member\'s', (tester) async {
      final api = FakeApi();
      api.profiles.add(const BirthProfile(id: 'mom', label: 'Mom', birthDate: '1960-01-01', birthTime: '06:00', placeName: 'Delhi, Delhi', moonSign: 1));
      await openChart(tester, api: api); // adds the "Me" profile second
      expect(api.kundliCalls, ['p1']);
    });

    testWidgets('on a narrow phone with big text the wheel and the cards do not overflow', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await openChart(tester);
      tester.view.physicalSize = const Size(960, 1920);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(k('seg-planets'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
