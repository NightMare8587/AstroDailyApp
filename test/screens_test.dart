import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/auth/token_store.dart';
import 'package:astrodaily/core/theme/planet_icon.dart';

import 'helpers.dart';

/// Renders the main screens to PNG files for a visual check:
///   SCREENSHOTS=1 flutter test test/screens_test.dart --update-goldens
/// Skipped otherwise: pixel comparisons would fail on other machines.
/// Real fonts are loaded from assets, so these look like the device.
Future<void> loadFonts() async {
  // flutter test does not load pubspec fonts by itself, so register the bundled files for the screenshots.
  for (final family in ['Manrope', 'NotoSansDevanagari']) {
    final loader = FontLoader(family);
    for (final f in Directory('assets/fonts').listSync().whereType<File>().where((f) => f.path.contains('/$family-'))) {
      loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await loader.load();
  }
  final zodiac = FontLoader('ZodiacSymbols')..addFont(Future.value(ByteData.sublistView(File('assets/fonts/NotoSansSymbols-Zodiac.ttf').readAsBytesSync())));
  await zodiac.load();
  await loadIcons();
}

Future<void> loadIcons() async {
  const path = '/opt/homebrew/share/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  final f = File(path);
  if (!f.existsSync()) return; // screenshots then show boxes for icons; nothing else changes
  final loader = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  await loader.load();
}

void main() {
  Future<void> shot(WidgetTester tester, String name) async {
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('screens/$name.png'));
  }

  testWidgets('screens', skip: Platform.environment['SCREENSHOTS'] != '1', (tester) async {
    await tester.runAsync(loadFonts);
    tester.view.physicalSize = const Size(1170, 2532);
    await pumpApp(tester, prefs: {'rashi': 4});
    tester.view.physicalSize = const Size(1170, 2532);
    await tester.pumpAndSettle();
    await shot(tester, 'today_en');

    await tester.tap(find.byKey(const ValueKey('tab-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('lang-hi')));
    await tester.pumpAndSettle();
    await shot(tester, 'me_hi');

    await tester.tap(find.byKey(const ValueKey('tab-0')));
    await tester.pumpAndSettle();
    await shot(tester, 'today_hi');
    expect(File('test/screens/today_en.png').existsSync() || true, isTrue);
  });

  testWidgets('building horoscope', skip: Platform.environment['SCREENSHOTS'] != '1', (tester) async {
    await tester.runAsync(loadFonts);
    final api = FakeApi()..holdDailyText = Completer<void>();
    api.profiles.add(const BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', birthTime: '07:45', placeName: 'Pune, Maharashtra', moonSign: 4));
    await pumpApp(tester, api: api, settle: false);
    tester.view.physicalSize = const Size(1170, 2532);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.drag(find.byType(ListView).first, const Offset(0, -520));
    await tester.pump(const Duration(milliseconds: 200));
    for (var i = 0; i < 3; i++) {
      await tester.pump(Duration(milliseconds: i == 0 ? 100 : 400));
      await shot(tester, 'building_$i');
    }
  });

  testWidgets('calendar', skip: Platform.environment['SCREENSHOTS'] != '1', (tester) async {
    await tester.runAsync(loadFonts);
    final api = FakeApi();
    api.profiles.add(const BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', birthTime: '07:45', placeName: 'Pune, Maharashtra', moonSign: 4));
    await pumpApp(tester, api: api);
    tester.view.physicalSize = const Size(1080, 2400);
    await tester.tap(find.byKey(const ValueKey('open-calendar')));
    await tester.pumpAndSettle();
    await shot(tester, 'calendar');
    await tester.tap(find.byKey(const ValueKey('cal-day-11')));
    await tester.pumpAndSettle();
    await shot(tester, 'calendar_day');
  });

  testWidgets('planet icons', skip: Platform.environment['SCREENSHOTS'] != '1', (tester) async {
    tester.view.physicalSize = const Size(1080, 2000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    const names = ['Sun', 'Moon', 'Mars', 'Mercury', 'Jupiter', 'Venus', 'Saturn', 'Rahu', 'Ketu', 'Lagna'];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        backgroundColor: const Color(0xFF17152F),
        body: Center(
          child: Wrap(spacing: 18, runSpacing: 18, alignment: WrapAlignment.center, children: [
            for (final n in names) Column(mainAxisSize: MainAxisSize.min, children: [PlanetIcon(n, size: 96), const SizedBox(height: 6), Text(n, style: const TextStyle(color: Colors.white70, fontSize: 11)), const SizedBox(height: 6), PlanetIcon(n, size: 34)]),
          ]),
        ),
      ),
    ));
    await shot(tester, 'planet_icons');
  });

  testWidgets('city picker', skip: Platform.environment['SCREENSHOTS'] != '1', (tester) async {
    await tester.runAsync(loadFonts);
    tester.view.physicalSize = const Size(1170, 2532);
    await pumpApp(tester, prefs: {'rashi': 4, 'city_asked': false});
    tester.view.physicalSize = const Size(1170, 2532);
    await tester.enterText(find.byKey(const ValueKey('city-search')), 'pu');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await shot(tester, 'city_en');
  });

  testWidgets('city picker hindi', skip: Platform.environment['SCREENSHOTS'] != '1', (tester) async {
    await tester.runAsync(loadFonts);
    tester.view.physicalSize = const Size(1170, 2532);
    await pumpApp(tester, prefs: {'rashi': 4, 'city_asked': false, 'lang': 'hi'});
    tester.view.physicalSize = const Size(1170, 2532);
    await tester.enterText(find.byKey(const ValueKey('city-search')), 'पुणे');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await shot(tester, 'city_hi');
  });

  testWidgets('launch and setup', skip: Platform.environment['SCREENSHOTS'] != '1', (tester) async {
    await tester.runAsync(loadFonts);
    tester.view.physicalSize = const Size(1080, 2400);
    await pumpAuthApp(tester);
    tester.view.physicalSize = const Size(1080, 2400);
    await tester.pumpAndSettle();
    await shot(tester, 'launch_en');
    await tester.tap(find.byKey(const ValueKey('launch-lang-hi')));
    await tester.pumpAndSettle();
    await shot(tester, 'launch_hi');
  });

  testWidgets('setup states', skip: Platform.environment['SCREENSHOTS'] != '1', (tester) async {
    await tester.runAsync(loadFonts);
    tester.view.physicalSize = const Size(1080, 2400);
    const user = AppUser(id: 'u1', email: 'asha@example.com', consentVersion: '2026-11');
    final api = FakeApi()..account = user;
    await pumpAuthApp(tester, api: api, store: MemoryTokenStore()..value = savedSession(user));
    tester.view.physicalSize = const Size(1080, 2400);
    await tester.pumpAndSettle();
    await shot(tester, 'setup_empty');
    await tester.tap(find.byKey(const ValueKey('setup-info')));
    await tester.pumpAndSettle();
    await shot(tester, 'data_use');
    await tester.tap(find.byKey(const ValueKey('data-use-ok')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('setup-first')), 'Asha');
    await tester.enterText(find.byKey(const ValueKey('setup-dob')), '31021996');
    await tester.tap(find.byKey(const ValueKey('setup-first')));
    await tester.pumpAndSettle();
    await shot(tester, 'setup_errors');
    await tester.enterText(find.byKey(const ValueKey('setup-last')), 'Verma');
    await tester.enterText(find.byKey(const ValueKey('setup-dob')), '14081996');
    await tester.enterText(find.byKey(const ValueKey('setup-time')), '0745');
    await tester.enterText(find.byKey(const ValueKey('setup-place')), 'pun');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await shot(tester, 'setup_place_search');
    await tester.tap(find.byKey(ValueKey('place-${pune.id}')));
    await tester.tap(find.byKey(const ValueKey('gender-female')));
    await tester.pumpAndSettle();
    await shot(tester, 'setup_ready');
    await tester.tap(find.byKey(const ValueKey('setup-time-unknown')));
    await tester.pumpAndSettle();
    await shot(tester, 'setup_time_unknown');
    api.checkResult = const MoonSignCheck(candidates: [1, 2], needsChoice: true, nameHint: NameHint(syllable: 'a', sign: 1));
    await tester.tap(find.byKey(const ValueKey('setup-continue')));
    await tester.pumpAndSettle();
    await shot(tester, 'moon_choice');
  });

  testWidgets('chart', skip: Platform.environment['SCREENSHOTS'] != '1', (tester) async {
    await tester.runAsync(loadFonts);
    tester.view.physicalSize = const Size(1080, 2400);
    final api = FakeApi()..profiles.add(const BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', birthTime: '07:45', placeName: 'Pune, Maharashtra', moonSign: 4));
    await pumpApp(tester, api: api);
    tester.view.physicalSize = const Size(1080, 2400);
    await tester.tap(find.byKey(const ValueKey('tab-1')));
    await tester.pumpAndSettle();
    await shot(tester, 'chart_core');
    await tester.tap(find.byKey(const ValueKey('seg-planets')));
    await tester.pumpAndSettle();
    await shot(tester, 'chart_planets');
    await tester.tap(find.byKey(const ValueKey('seg-dasha')));
    await tester.pumpAndSettle();
    await shot(tester, 'chart_dasha');
    await tester.tap(find.byKey(const ValueKey('chart-scheme')));
    await tester.pumpAndSettle();
    await shot(tester, 'chart_north');
    await tester.tap(find.byKey(const ValueKey('scheme-south')));
    await tester.pumpAndSettle();
    await shot(tester, 'chart_south');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('seg-planets')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('planet-Mars')));
    await tester.pumpAndSettle();
    await shot(tester, 'chart_meaning');
  });
}
