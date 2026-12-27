import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:astrodaily/features/auth/launch_screen.dart' show ZodiacRow;
import 'package:astrodaily/features/chart/match_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  testWidgets('empty state renders hero glyph, koota grid, and bottom-pinned CTA without scrolling', (tester) async {
    final api = FakeApi()
      ..profiles.add(const BirthProfile(
        id: 'p1',
        label: 'Me',
        birthDate: '1990-01-02',
        birthTime: '07:45',
        placeName: 'Pune',
        moonSign: 6, // Virgo
      ));

    await pumpApp(tester, api: api);
    await tester.ensureVisible(find.byKey(const ValueKey('explore-tile-match')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('explore-tile-match')));
    await tester.pumpAndSettle();

    expect(find.byType(MatchPage), findsOneWidget);
    expect(find.byKey(const ValueKey('match-hero')), findsOneWidget);
    expect(find.byKey(const ValueKey('match-hero-you-glyph')), findsOneWidget);
    expect(find.text(ZodiacRow.glyphs[5]), findsOneWidget);
    expect(find.byKey(const ValueKey('match-hero-them')), findsOneWidget);
    expect(find.text('?'), findsOneWidget);
    expect(find.text('How well do you two match?'), findsOneWidget);
    expect(find.text('A 36-point Vedic guna match from both birth charts'), findsOneWidget);
    expect(find.text('Choose a person'), findsNothing);

    expect(find.text('What gets checked'), findsOneWidget);
    expect(find.text('points'), findsOneWidget);
    for (final (key, name, pts) in [
      ('gana', 'Gana', '6'),
      ('bhakoot', 'Bhakoot', '7'),
      ('nadi', 'Nadi', '8'),
      ('graha_maitri', 'Graha Maitri', '5'),
      ('yoni', 'Yoni', '4'),
      ('tara', 'Tara', '3'),
      ('vashya', 'Vashya', '2'),
      ('varna', 'Varna', '1'),
    ]) {
      final tile = find.byKey(ValueKey('match-koota-$key'));
      expect(tile, findsOneWidget);
      expect(find.descendant(of: tile, matching: find.text(name)), findsOneWidget);
      expect(find.descendant(of: tile, matching: find.text(pts)), findsOneWidget);
    }

    expect(find.text('You need their birth date, time and place'), findsOneWidget);
    expect(find.text('Add their birth details'), findsOneWidget);
    final addRect = tester.getRect(find.byKey(const ValueKey('match-add')));
    expect(addRect.bottom, lessThanOrEqualTo(800));
    expect(addRect.top, greaterThan(0));
  });

  testWidgets('unknown Moon sign shows neutral person icon without spinner', (tester) async {
    SharedPreferences.setMockInitialValues({'city_asked': true});
    final sp = await SharedPreferences.getInstance();
    final api = FakeApi()
      ..profiles.add(const BirthProfile(
        id: 'p1',
        label: 'Me',
        birthDate: '1990-01-02',
        birthTime: null,
        placeName: 'Pune',
        moonSign: null,
      ));

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        apiClientProvider.overrideWithValue(api),
        analyticsBackendProvider.overrideWithValue(RecordingAnalytics()),
      ],
      child: const MaterialApp(home: MatchPage()),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('match-hero-you-fallback')), findsOneWidget);
    expect(find.byKey(const ValueKey('match-hero-you-glyph')), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('saved people sit between hero and What gets checked and keep Needs birth time behavior', (tester) async {
    final api = FakeApi()
      ..profiles.addAll([
        const BirthProfile(
          id: 'p1',
          label: 'Me',
          birthDate: '1990-01-02',
          birthTime: '07:45',
          placeName: 'Pune',
          moonSign: 4,
        ),
        const BirthProfile(
          id: 'p2',
          label: 'Riya',
          birthDate: '1992-11-03',
          birthTime: '06:15',
          placeName: 'Pune',
        ),
        const BirthProfile(
          id: 'p3',
          label: 'Dad',
          birthDate: '1960-01-01',
          placeName: 'Pune',
        ),
      ]);

    await pumpApp(tester, api: api);
    await tester.ensureVisible(find.byKey(const ValueKey('explore-tile-match')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('explore-tile-match')));
    await tester.pumpAndSettle();

    final heroBottom = tester.getBottomLeft(find.byKey(const ValueKey('match-hero'))).dy;
    final p2Top = tester.getTopLeft(find.byKey(const ValueKey('match-person-p2'))).dy;
    final kootaTop = tester.getTopLeft(find.byKey(const ValueKey('match-koota-gana'))).dy;
    expect(p2Top, greaterThan(heroBottom));
    expect(kootaTop, greaterThan(p2Top));

    expect(find.text('Needs birth time'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('match-person-p3')));
    await tester.pumpAndSettle();
    expect(api.matchCalls, isEmpty);

    await tester.tap(find.byKey(const ValueKey('match-person-p2')));
    await tester.pumpAndSettle();
    expect(api.matchCalls, ['p2']);
    expect(find.byType(MatchResultPage), findsOneWidget);
  });

  testWidgets('Hindi and large text scale on small screen render without overflow and keep CTA reachable', (tester) async {
    SharedPreferences.setMockInitialValues({'city_asked': true, 'lang': 'hi'});
    final sp = await SharedPreferences.getInstance();
    final api = FakeApi()
      ..profiles.add(const BirthProfile(
        id: 'p1',
        label: 'Me',
        birthDate: '1990-01-02',
        birthTime: '07:45',
        placeName: 'Pune',
        moonSign: 2,
      ));

    tester.view.physicalSize = const Size(960, 1920); // 320x640 logical at dpr 3
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(() {
      tester.view.reset();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });

    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        apiClientProvider.overrideWithValue(api),
        analyticsBackendProvider.overrideWithValue(RecordingAnalytics()),
      ],
      child: const MaterialApp(home: MatchPage()),
    ));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('आप दोनों का मेल कैसा है?'), findsOneWidget);
    expect(find.text('उनका जन्म विवरण जोड़ें'), findsOneWidget);
    final addRect = tester.getRect(find.byKey(const ValueKey('match-add')));
    expect(addRect.bottom, lessThanOrEqualTo(640));
  });
}
