import 'dart:async';

import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/auth/token_store.dart';
import 'package:astrodaily/core/state/auth.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:astrodaily/core/theme/tokens.dart';
import 'package:astrodaily/features/auth/birth_details_page.dart';
import 'package:astrodaily/features/auth/launch_screen.dart' show ZodiacRow;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

Future<FakeApi> _pumpAddPerson(
  WidgetTester tester, {
  bool other = true,
  String lang = 'en',
  FakeApi? api,
  int? moonSign = 6,
  Size physicalSize = const Size(1080, 2400),
}) async {
  SharedPreferences.setMockInitialValues({'city_asked': true, 'lang': lang});
  final sp = await SharedPreferences.getInstance();
  final a = api ?? FakeApi();
  a.account = readyUser;
  if (moonSign != null) {
    a.profiles.add(BirthProfile(
      id: 'p1',
      label: 'Me',
      birthDate: '1990-01-02',
      birthTime: '07:45',
      placeName: 'Pune',
      moonSign: moonSign,
    ));
  }
  tester.view.physicalSize = physicalSize;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(sp),
      apiClientProvider.overrideWithValue(a),
      tokenStoreProvider.overrideWithValue(MemoryTokenStore()..value = savedSession(readyUser)),
      analyticsBackendProvider.overrideWithValue(RecordingAnalytics()),
    ],
    child: MaterialApp(home: BirthDetailsPage(other: other)),
  ));
  await tester.pumpAndSettle();
  return a;
}

void main() {
  testWidgets('empty other mode shows header pair, cards, time note, and dim bottom CTA', (tester) async {
    await _pumpAddPerson(tester);

    expect(find.byKey(const ValueKey('match-hero-you-glyph')), findsOneWidget);
    expect(find.text(ZodiacRow.glyphs[5]), findsOneWidget);
    expect(find.byKey(const ValueKey('match-hero-them')), findsOneWidget);
    expect(find.text('?'), findsOneWidget);
    expect(find.text('Add their details to see your match'), findsOneWidget);
    expect(find.text('Ask them, or check their birth certificate.'), findsOneWidget);
    expect(find.text('Saved privately to your account'), findsOneWidget);
    expect(find.text('See our match'), findsOneWidget);

    final ink = tester.widget<Ink>(find.ancestor(
      of: find.byKey(const ValueKey('birth-save')),
      matching: find.byType(Ink),
    ));
    final dec = ink.decoration as BoxDecoration;
    expect(dec.gradient, isNull);
    expect(dec.color, Night.surfaceRaised);
  });

  testWidgets('handles ASCII, Hindi, and emoji initials cleanly and transitions to Ready gradient when filled', (tester) async {
    await _pumpAddPerson(tester);

    await tester.enterText(find.byKey(const ValueKey('person-name')), 'priya');
    await tester.pump();
    expect(find.byKey(const ValueKey('match-hero-them-initial')), findsOneWidget);
    expect(find.text('P'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('person-name')), 'प्रिया');
    await tester.pump();
    expect(find.byKey(const ValueKey('match-hero-them-initial')), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('person-name')), '😊');
    await tester.pump();
    expect(find.text('😊'), findsWidgets);

    await tester.enterText(find.byKey(const ValueKey('person-name')), 'Priya');
    await tester.pump();

    for (final key in ['birth-date', 'birth-time']) {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const ValueKey('birth-place')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('city-search')), 'pun');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('city-${pune.id}')));
    await tester.pumpAndSettle();

    expect(find.text('Ready. See how you and Priya match.'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(4));

    final ink = tester.widget<Ink>(find.ancestor(
      of: find.byKey(const ValueKey('birth-save')),
      matching: find.byType(Ink),
    ));
    final dec = ink.decoration as BoxDecoration;
    expect(dec.gradient, Night.glowDeep);
  });

  testWidgets('validation shows empty name and Me errors visibly while pinned at bottom', (tester) async {
    await _pumpAddPerson(tester);

    await tester.tap(find.byKey(const ValueKey('birth-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('birth-error')), findsOneWidget);
    expect(find.text('Enter a name.'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('person-name')), 'Me');
    await tester.tap(find.byKey(const ValueKey('birth-save')));
    await tester.pumpAndSettle();
    expect(find.text('Choose a name other than Me.'), findsOneWidget);
  });

  testWidgets('own birth details mode (other: false) remains unchanged', (tester) async {
    await _pumpAddPerson(tester, other: false, moonSign: null);

    expect(find.text('Your birth details'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
    expect(find.byKey(const ValueKey('match-hero-them')), findsNothing);
    expect(find.byKey(const ValueKey('person-name')), findsNothing);
    expect(find.text('See our match'), findsNothing);
  });

  testWidgets('Hindi, open keyboard, small screen and large text scale show no overflow with reachable name and button', (tester) async {
    SharedPreferences.setMockInitialValues({'city_asked': true, 'lang': 'hi'});
    final sp = await SharedPreferences.getInstance();
    final api = FakeApi();

    tester.view.physicalSize = const Size(960, 1920); // 320x640
    tester.view.devicePixelRatio = 3;
    tester.view.viewInsets = const FakeViewPadding(bottom: 840); // simulated keyboard open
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
      child: const MaterialApp(home: BirthDetailsPage(other: true)),
    ));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('person-name')), findsOneWidget);
    expect(find.byKey(const ValueKey('birth-save')), findsOneWidget);
    expect(find.text('हमारा मिलान देखें'), findsOneWidget);
    final saveRect = tester.getRect(find.byKey(const ValueKey('birth-save')));
    expect(saveRect.bottom, lessThanOrEqualTo(640 - 280));
  });

  testWidgets('shows spinner inside See our match while createProfile is in flight', (tester) async {
    final completer = Completer<BirthProfile>();
    final api = _HeldCreateApi(completer);
    await _pumpAddPerson(tester, api: api);

    await tester.enterText(find.byKey(const ValueKey('person-name')), 'Priya');
    for (final key in ['birth-date', 'birth-time']) {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const ValueKey('birth-place')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('city-search')), 'pun');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('city-${pune.id}')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('birth-save')));
    await tester.pump();
    expect(find.descendant(of: find.byKey(const ValueKey('birth-save')), matching: find.byType(CircularProgressIndicator)), findsOneWidget);
    expect(find.text('See our match'), findsNothing);

    completer.complete(const BirthProfile(id: 'p9', label: 'Priya', birthDate: '1995-01-01', birthTime: '12:00', placeName: 'Pune'));
    await tester.pumpAndSettle();
  });
}

class _HeldCreateApi extends FakeApi {
  _HeldCreateApi(this._completer);
  final Completer<BirthProfile> _completer;

  @override
  Future<BirthProfile> createProfile({required String label, required String birthDate, required String? birthTime, required int placeId, String? relation, int? moonSign}) =>
      _completer.future;
}
