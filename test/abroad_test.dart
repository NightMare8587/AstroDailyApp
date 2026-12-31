import 'dart:async';
import 'dart:convert';
import 'dart:ui' show Tristate;

import 'package:astrodaily/core/api/api_client.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/auth/session.dart';
import 'package:astrodaily/core/auth/token_store.dart';
import 'package:astrodaily/core/i18n/strings.dart';
import 'package:astrodaily/core/state/phone_country.dart';
import 'package:astrodaily/features/chart/match_page.dart';
import 'package:astrodaily/features/premium/paywall_parts.dart';
import 'package:astrodaily/features/premium/paywall_price.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers.dart';
import 'screens_test.dart' show loadFonts;

/// People outside India (build 23). The fake server answers in the agreed shapes.
Finder k(String key) => find.byKey(ValueKey(key));

const newcomer = AppUser(id: 'u1', email: 'asha@example.com', name: 'Asha Verma', consentVersion: '2026-11');

Future<Harness> openSetup(WidgetTester tester, {String? phone = 'GB', String lang = 'en', FakeApi? api}) {
  final user = AppUser(id: newcomer.id, email: newcomer.email, name: newcomer.name, consentVersion: newcomer.consentVersion, language: lang);
  final a = (api ?? FakeApi())..account = user;
  return pumpAuthApp(tester, prefs: {'lang': lang}, api: a, store: MemoryTokenStore()..value = savedSession(user), overrides: [phoneIn(phone)]);
}

Future<void> narrowBigText(WidgetTester tester) async {
  tester.view.physicalSize = const Size(320 * 3, 640 * 3);
  tester.platformDispatcher.textScaleFactorTestValue = 1.3;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpAndSettle();
}

Future<void> bornIn(WidgetTester tester, String query, Place place) async {
  await tester.enterText(k('setup-place'), query);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
  await tapKey(tester, ValueKey('place-${place.id}'));
}

bool on(WidgetTester tester, String key) => tester.getSemantics(k(key)).flagsCollection.isEnabled == Tristate.isTrue;

double noteOpacity(WidgetTester tester) => tester.widget<AnimatedOpacity>(k('astrology-note')).opacity;

void main() {
  group('the phone\'s country', () {
    Future<String?> read(WidgetTester tester, Future<Object?> Function() answer) {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(phoneCountryChannel, (_) => answer());
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(phoneCountryChannel, null));
      return readPhoneCountry();
    }

    testWidgets('is the network\'s, else the SIM\'s, as two capital letters, or unknown', (tester) async {
      expect(await read(tester, () async => ['gb', 'in']), 'GB'); // an Indian SIM abroad
      expect(await read(tester, () async => ['in', 'gb']), 'IN');
      expect(await read(tester, () async => ['', 'ca']), 'CA'); // no signal
      expect(await read(tester, () async => [null, 'ca']), 'CA');
      expect(await read(tester, () async => ['', null]), isNull);
      expect(await read(tester, () async => null), isNull);
      expect(await read(tester, () async => throw Exception('no telephony')), isNull);
    });
  });

  group('what is sent and read', () {
    late List<http.Request> sent;
    ApiClient client(Object Function(http.Request r) answer, {int status = 200}) {
      sent = [];
      final web = MockClient((r) async {
        sent.add(r);
        return http.Response.bytes(utf8.encode(jsonEncode(answer(r))), status);
      });
      final store = MemoryTokenStore()..value = savedSession(newcomer);
      return ApiClient(client: web, baseUrl: 'https://x.test', session: Session(store: store, client: web, baseUrl: 'https://x.test', onSignedOut: () {}));
    }

    const londonJson = {'id': 2643743, 'name': 'London', 'name_hi': null, 'state': 'England', 'district': null, 'country_code': 'GB', 'country_name': 'United Kingdom', 'country_name_hi': 'यूनाइटेड किंगडम'};

    test('the search sends the country only when given, and reads the country names', () async {
      final api = client((_) => {'results': [londonJson], 'similar': false});
      final place = (await api.searchPlaces('lon', country: 'GB')).places.single;
      expect(sent.single.url.queryParameters, {'q': 'lon', 'limit': '8', 'country': 'GB'});
      expect(place.label('en'), 'London, United Kingdom');
      expect(place.label('hi'), 'London, यूनाइटेड किंगडम');
      expect(place.detail(), 'England');
      expect(Place.fromJson(jsonDecode(jsonEncode(place.toJson())) as Map<String, dynamic>).label('en'), 'London, United Kingdom'); // remembered on the phone
      await api.searchPlaces('lon');
      expect(sent.last.url.queryParameters.containsKey('country'), isFalse);
    });

    test('an older server without country names still gives a usable label', () {
      final old = {...londonJson}..removeWhere((key, _) => key.startsWith('country_name'));
      expect(Place.fromJson(old).label('en'), 'London, England');
    });

    test('a city that is its own country is named once', () {
      const singapore = Place(id: 1880252, name: 'Singapore', countryCode: 'SG', countryName: 'Singapore');
      expect(singapore.label('en'), 'Singapore');
    });

    test('countries and states', () async {
      final api = client((r) => r.url.path.endsWith('countries')
          ? {'results': [{'code': 'CA', 'name': 'Canada', 'name_hi': 'कनाडा', 'place_id': 6167865}]}
          : {'results': [{'name': 'Ontario', 'place_id': 7}]});
      final canada = (await api.placeCountries()).single;
      final ontario = (await api.placeStates('CA')).single;
      expect(sent.map((r) => r.url.toString()), ['https://x.test/v1/places/countries', 'https://x.test/v1/places/states?country=CA']);
      expect(approximatePlace(canada, null).label('hi'), 'कनाडा');
      expect(approximatePlace(canada, null).id, 6167865);
      expect(approximatePlace(canada, ontario).label('en'), 'Ontario, Canada');
      expect(approximatePlace(canada, ontario).id, 7);
    });

    test('an older server without them is an ordinary failure', () async {
      final api = client((_) => {'detail': 'Not Found'}, status: 404);
      await expectLater(api.placeCountries(), throwsA(isA<ApiException>()));
      await expectLater(api.placeStates('CA'), throwsA(isA<ApiException>()));
    });

    test('sign-up sends the new fields only when there is something to say', () async {
      final api = client((_) => {'id': 'u1', 'email': 'a@b.c'});
      await api.session!.load();
      await api.setup(firstName: 'A', lastName: 'B', dateOfBirth: '1996-03-14', birthPlaceId: 1);
      final plain = jsonDecode(sent.last.body) as Map;
      expect(plain.keys, isNot(contains('birth_place_approximate')));
      expect(plain.keys, isNot(contains('astrology_known')));
      await api.setup(firstName: 'A', lastName: 'B', dateOfBirth: '1996-03-14', birthPlaceId: 1, birthPlaceApproximate: true, astrologyKnown: AstrologyKnown.notSure);
      final abroad = jsonDecode(sent.last.body) as Map;
      expect(abroad['birth_place_approximate'], isTrue);
      expect(abroad['astrology_known'], 'not_sure');
    });

    test('a real birth city clears the flag', () async {
      final api = client((_) => {'id': 'p1', 'label': 'Me', 'birth_date': '1996-03-14', 'birth_time': '07:45:00', 'birth_place_approximate': false});
      await api.session!.load();
      final p = await api.setBirthPlace('p1', 2643743);
      expect(jsonDecode(sent.last.body), {'place_id': 2643743, 'birth_place_approximate': false});
      expect(p.exact, isTrue);
    });

    test('a profile is exact only with a time and a city', () {
      Map<String, dynamic> profile(String? time, bool? approximate) => {'id': 'p', 'label': 'Me', 'birth_date': '1996-03-14', 'birth_time': time, 'birth_place_approximate': ?approximate};
      expect(BirthProfile.fromJson(profile('07:45:00', null)).exact, isTrue); // an older server
      expect(BirthProfile.fromJson(profile('07:45:00', true)).exact, isFalse);
      expect(BirthProfile.fromJson(profile(null, false)).exact, isFalse);
    });
  });

  group('sign-up', () {
    testWidgets('abroad: the search is worldwide with the phone\'s country first and shows the country', (tester) async {
      final h = await openSetup(tester);
      await tester.enterText(k('setup-place'), 'lon');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(h.api.searchCountries, ['GB']);
      expect(find.text('London, United Kingdom'), findsOneWidget);
      expect(find.text('England'), findsOneWidget);
    });

    testWidgets('born in India with the phone in India, or in an unknown country, the page is as before: no question, no link, no date in words', (tester) async {
      for (final phone in ['IN', null]) {
        final h = await openSetup(tester, phone: phone);
        expect(k('setup-place-unknown'), findsNothing);
        await completeBirthDetails(tester);
        expect(h.api.searchCountries, ['IN']);
        expect(find.text('14 August 1996'), findsNothing);
        await tapKey(tester, const ValueKey('setup-continue'));
        expect(k('astrology-title'), findsNothing);
        expect(h.api.lastSetup!.containsKey('astrology'), isFalse);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('the question depends on the birth place only, not on the phone\'s country', (tester) async {
      for (final (phone, query, place, asked) in [('IN', 'lon', london, true), (null, 'lon', london, true), ('GB', 'lon', london, true), ('GB', 'pun', pune, false), ('IN', 'pun', pune, false)]) {
        final h = await openSetup(tester, phone: phone);
        await completeBirthDetails(tester, pickPlace: false);
        await bornIn(tester, query, place);
        await tapKey(tester, const ValueKey('setup-continue'));
        expect(k('astrology-title'), asked ? findsOneWidget : findsNothing, reason: '$phone $query');
        expect(h.api.lastSetup == null, asked, reason: '$phone $query');
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('the note shows only for Western and Not sure, and the answer is saved with the sign-up', (tester) async {
      final h = await openSetup(tester);
      await completeBirthDetails(tester, pickPlace: false);
      await bornIn(tester, 'lon', london);
      await tapKey(tester, const ValueKey('setup-continue'));
      expect(find.text('Which astrology do you follow?'), findsOneWidget);
      expect(on(tester, 'astrology-continue'), isFalse);
      expect(noteOpacity(tester), 0);
      await tapKey(tester, const ValueKey('astrology-vedic'));
      expect(noteOpacity(tester), 0);
      await tapKey(tester, const ValueKey('astrology-western'));
      expect(noteOpacity(tester), 1);
      await tapKey(tester, const ValueKey('astrology-notSure'));
      expect(noteOpacity(tester), 1);
      await tapKey(tester, const ValueKey('astrology-continue'));
      expect(h.api.lastSetup!['astrology'], 'not_sure');
      expect(h.api.lastSetup!['place'], london.id);
      expect(h.api.log.where((l) => l == 'setup'), hasLength(1));
    });

    testWidgets('going back loses nothing, and a failed save does not ask again', (tester) async {
      final h = await openSetup(tester);
      await completeBirthDetails(tester, pickPlace: false);
      await bornIn(tester, 'lon', london);
      await tapKey(tester, const ValueKey('setup-continue'));
      await tapKey(tester, const ValueKey('astrology-western'));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(h.api.lastSetup, isNull);
      expect(find.text('14 / 08 / 1996'), findsOneWidget);
      expect(find.text('07 : 45'), findsOneWidget);
      expect(find.text('London, United Kingdom'), findsOneWidget);

      h.api.updateFails = true;
      await tapKey(tester, const ValueKey('setup-continue'));
      expect(noteOpacity(tester), 1); // Western is still picked
      await tapKey(tester, const ValueKey('astrology-continue'));
      expect(k('setup-failed'), findsOneWidget);
      h.api.updateFails = false;
      await tapKey(tester, const ValueKey('setup-continue'));
      expect(k('astrology-title'), findsNothing);
      expect(h.api.lastSetup!['astrology'], 'western');
    });

    testWidgets('going back from the Moon sign page lets the answer be changed; a failed save does not ask again; the step counts once', (tester) async {
      final h = await openSetup(tester, api: FakeApi()..checkResult = const MoonSignCheck(candidates: [4, 5], needsChoice: true));
      await completeBirthDetails(tester, unknownTime: true, pickPlace: false);
      await bornIn(tester, 'lon', london);
      await tapKey(tester, const ValueKey('setup-continue'));
      await tapKey(tester, const ValueKey('astrology-western'));
      await tapKey(tester, const ValueKey('astrology-continue'));
      expect(k('moon-choice-title'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('setup-continue'));
      expect(noteOpacity(tester), 1); // Western is still picked
      await tapKey(tester, const ValueKey('astrology-vedic'));
      await tapKey(tester, const ValueKey('astrology-continue'));
      await tapKey(tester, const ValueKey('moon-choice-5'));
      h.api.updateFails = true;
      await tapKey(tester, const ValueKey('moon-choice-confirm'));
      expect(k('setup-failed'), findsOneWidget);
      h.api.updateFails = false;
      await tapKey(tester, const ValueKey('setup-continue'));
      expect(k('astrology-title'), findsNothing);
      await tapKey(tester, const ValueKey('moon-choice-5'));
      await tapKey(tester, const ValueKey('moon-choice-confirm'));
      expect(h.api.lastSetup, allOf(containsPair('astrology', 'vedic'), containsPair('moon', 5)));
      expect(analyticsLog.events.where((e) => e.contains('astrology')), hasLength(1));
    });

    testWidgets('the typed date is shown in words, in both languages', (tester) async {
      await openSetup(tester);
      await tester.enterText(k('setup-dob'), '14031996');
      await tester.pumpAndSettle();
      expect(find.text('14 March 1996'), findsOneWidget);
      await tapKey(tester, const ValueKey('setup-lang-hi'));
      expect(find.text('14 मार्च 1996'), findsOneWidget);
    });

    testWidgets('unknown birth place: a country and a state go as an approximate place', (tester) async {
      final h = await openSetup(tester, phone: 'CA');
      await completeBirthDetails(tester, unknownTime: true, pickPlace: false);
      await tapKey(tester, const ValueKey('setup-place-unknown'));
      expect(tester.widget<TextField>(k('setup-place')).enabled, isFalse);
      expect(on(tester, 'setup-continue'), isFalse);
      await tapKey(tester, const ValueKey('setup-country'));
      await tester.enterText(k('pick-search'), 'can');
      await tester.pumpAndSettle();
      expect(k('pick-India'), findsNothing);
      await tapKey(tester, const ValueKey('pick-Canada'));
      expect(on(tester, 'setup-continue'), isTrue); // the state is optional
      await tapKey(tester, const ValueKey('setup-state'));
      await tapKey(tester, const ValueKey('pick-British Columbia'));
      expect(find.text('British Columbia'), findsOneWidget);
      await tapKey(tester, const ValueKey('setup-continue'));
      await tapKey(tester, const ValueKey('astrology-vedic'));
      await tapKey(tester, const ValueKey('astrology-continue'));
      expect(h.api.checks.single, containsPair('approximate', true));
      expect(h.api.lastSetup, allOf(containsPair('place', 6173331), containsPair('approximate', true)));
    });

    testWidgets('the question does not wait for the phone\'s country', (tester) async {
      final user = newcomer;
      await pumpAuthApp(tester, api: FakeApi()..account = user, store: MemoryTokenStore()..value = savedSession(user), overrides: [
        phoneCountryProvider.overrideWith((ref) => Completer<String?>().future), // never answers
      ]);
      await completeBirthDetails(tester, pickPlace: false);
      await bornIn(tester, 'lon', london);
      await tapKey(tester, const ValueKey('setup-continue'));
      expect(k('astrology-title'), findsOneWidget);
    });

    testWidgets('unknown birth place: choosing India as the country asks nothing', (tester) async {
      final h = await openSetup(tester);
      await completeBirthDetails(tester, pickPlace: false);
      await tapKey(tester, const ValueKey('setup-place-unknown'));
      await tapKey(tester, const ValueKey('setup-country'));
      await tapKey(tester, const ValueKey('pick-India'));
      await tapKey(tester, const ValueKey('setup-continue'));
      expect(k('astrology-title'), findsNothing);
      expect(h.api.lastSetup, allOf(containsPair('place', 1275339), containsPair('approximate', true)));
      expect(h.api.lastSetup!.containsKey('astrology'), isFalse);
    });

    testWidgets('unknown birth place: the state can be taken back, and a country without states shows none', (tester) async {
      await openSetup(tester, phone: 'CA');
      await tapKey(tester, const ValueKey('setup-place-unknown'));
      await tapKey(tester, const ValueKey('setup-country'));
      await tapKey(tester, const ValueKey('pick-Canada'));
      await tapKey(tester, const ValueKey('setup-state'));
      await tapKey(tester, const ValueKey('pick-Ontario'));
      await tapKey(tester, const ValueKey('setup-state'));
      await tapKey(tester, const ValueKey('pick-none'));
      expect(find.text('Choose state'), findsOneWidget);
      await tapKey(tester, const ValueKey('setup-country'));
      await tapKey(tester, const ValueKey('pick-Singapore'));
      expect(k('setup-state'), findsNothing);
    });

    testWidgets('an older server without the lists: it says so, and the city search still works', (tester) async {
      final h = await openSetup(tester, api: FakeApi()..countriesFail = true);
      await completeBirthDetails(tester, pickPlace: false);
      await tapKey(tester, const ValueKey('setup-place-unknown'));
      await tapKey(tester, const ValueKey('setup-country'));
      expect(k('pick-error'), findsOneWidget);
      h.api.countriesFail = false;
      await tapKey(tester, const ValueKey('pick-retry'));
      expect(k('pick-Canada'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('setup-place-unknown'));
      await bornIn(tester, 'lon', london);
      expect(on(tester, 'setup-continue'), isTrue);
    });

    for (final lang in ['en', 'hi']) {
      testWidgets('the new parts fit a 320 wide phone with text at 1.3 ($lang)', (tester) async {
        await tester.runAsync(loadFonts); // the test font is far wider than the real one
        await openSetup(tester, lang: lang);
        await narrowBigText(tester);
        final s = Strings(lang);
        await completeBirthDetails(tester, pickPlace: false);
        await tapKey(tester, const ValueKey('setup-place-unknown'));
        expect(find.text(s.unknownPlace), findsOneWidget);
        await tapKey(tester, const ValueKey('setup-country'));
        await tapKey(tester, const ValueKey('pick-Canada'));
        await tapKey(tester, const ValueKey('setup-state'));
        await tapKey(tester, const ValueKey('pick-British Columbia'));
        await tapKey(tester, const ValueKey('setup-place-unknown'));
        await bornIn(tester, 'lon', london);
        await tapKey(tester, const ValueKey('setup-continue'));
        expect(find.text(s.astroKnowTitle), findsOneWidget);
        for (final option in ['western', 'notSure', 'vedic']) {
          await tapKey(tester, ValueKey('astrology-$option'));
        }
        // Side by side and equally high, with every word inside its card.
        final vedic = tester.getRect(k('astrology-vedic')), western = tester.getRect(k('astrology-western'));
        expect(vedic.top, western.top);
        expect(vedic.height, western.height);
        expect(vedic.right, lessThan(western.left));
        for (final (text, card) in [(s.astroVedic, vedic), (s.astroVedicSub, vedic), (s.astroWestern, western), (s.astroWesternSub, western)]) {
          final words = tester.renderObject<RenderBox>(find.text(text));
          expect(card.expandToInclude(tester.getRect(find.text(text))), card, reason: text);
          expect(words.getMinIntrinsicWidth(double.infinity), lessThanOrEqualTo(words.size.width), reason: text); // no word is split
        }
        for (final text in [s.astroKnowTitle, s.astroKnowSub, s.astroNotSure, s.astroNote]) {
          final r = tester.getRect(find.text(text));
          expect(r.left >= 0 && r.right <= 320, isTrue, reason: text);
        }
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('the home city', () {
    testWidgets('abroad without one, Today asks for it even if it was skipped before', (tester) async {
      final api = await pumpApp(tester, prefs: {'rashi': 4, 'city_asked': true}, overrides: [phoneIn('GB')]);
      expect(find.text('Where do you currently live?'), findsOneWidget);
      expect(api.calls, isEmpty); // no card for New Delhi
      expect(find.textContaining('New Delhi'), findsNothing);
      await tester.enterText(k('city-search'), 'lon');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(api.searchCountries, ['GB']);
      await tapKey(tester, ValueKey('city-${london.id}'));
      expect(api.calls.single.placeId, london.id);
      expect(find.text('London, United Kingdom'), findsOneWidget);
    });

    testWidgets('in India, or in an unknown country, a skipped city stays New Delhi', (tester) async {
      for (final phone in ['IN', null]) {
        final api = await pumpApp(tester, prefs: {'rashi': 4, 'city_asked': true}, overrides: [phoneIn(phone)]);
        expect(find.text('New Delhi'), findsOneWidget);
        expect(api.calls, hasLength(1));
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('coming back to the app in an unknown country keeps Today and its scroll position while the country is read again', (tester) async {
      var reads = 0;
      final again = Completer<String?>();
      await pumpApp(tester, prefs: {'rashi': 4, 'city_asked': true}, overrides: [
        phoneCountryProvider.overrideWith((ref) => ++reads == 1 ? Future.value(null) : again.future),
      ]);
      final list = find.byType(Scrollable).first;
      await tester.drag(list, const Offset(0, -300));
      await tester.pumpAndSettle();
      final at = tester.state<ScrollableState>(list).position.pixels;
      expect(at, greaterThan(0));
      Future<void> still() async {
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          expect(find.byType(CircularProgressIndicator), findsNothing);
          expect(tester.state<ScrollableState>(find.byType(Scrollable).first).position.pixels, at);
        }
      }

      for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused, AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await still();
      expect(reads, 2); // it is being read again
      again.complete(null);
      await still();
    });

    testWidgets('abroad, Me never names or offers New Delhi', (tester) async {
      await pumpApp(tester, prefs: {'rashi': 4}, overrides: [phoneIn('GB')]);
      await tester.tap(k('tab-4'));
      await tester.pumpAndSettle();
      expect(find.text('Choose city'), findsOneWidget);
      await tapKey(tester, const ValueKey('me-city'));
      await tester.enterText(k('city-search'), 'lon');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tapKey(tester, ValueKey('city-${london.id}'));
      await tapKey(tester, const ValueKey('me-city'));
      expect(k('city-skip'), findsNothing);
      expect(find.textContaining('New Delhi'), findsNothing);
    });
  });

  group('only the country of birth is known', () {
    const rough = BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-03-14', birthTime: '07:45', placeName: 'Canada', moonSign: 4, placeApproximate: true);
    const home = {'home_place': '{"id":2643743,"name":"London","country_code":"GB","country_name":"United Kingdom"}'};

    testWidgets('the chart asks for the city instead of a chart, and saves it into the profile', (tester) async {
      final api = FakeApi()..profiles.add(rough);
      await pumpApp(tester, api: api, prefs: home, overrides: [phoneIn('GB')]);
      expect(k('planets-entry'), findsNothing);
      await tester.tap(k('tab-1'));
      await tester.pumpAndSettle();
      expect(api.kundliCalls, isEmpty);
      expect(k('chart-moon-only'), findsOneWidget);
      expect(k('chart-needs-time'), findsNothing);
      expect(find.text('The full chart needs your birth city'), findsOneWidget);
      expect(find.text('Without the city we cannot place your lagna, houses or running period.'), findsOneWidget);
      await tapKey(tester, const ValueKey('chart-add-city'));
      api.placeFails = true;
      await tester.enterText(k('city-search'), 'lon');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tapKey(tester, ValueKey('city-${london.id}'));
      expect(k('city-failed'), findsOneWidget);
      api.placeFails = false;
      await tapKey(tester, ValueKey('city-${london.id}'));
      expect(api.lastSetPlace, {'id': 'p1', 'place': london.id, 'moon': null});
      expect(api.kundliCalls, ['p1']);
    });

    testWidgets('without a time the new city may need the Moon sign chosen again', (tester) async {
      final api = FakeApi()
        ..profiles.add(const BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-03-14', placeName: 'Canada', moonSign: 4, placeApproximate: true))
        ..checkResult = const MoonSignCheck(candidates: [5, 6], needsChoice: true);
      await pumpApp(tester, api: api, prefs: home, overrides: [phoneIn('GB')]);
      await tester.tap(k('tab-1'));
      await tester.pumpAndSettle();
      expect(find.text('The full chart needs your birth time and city'), findsOneWidget);
      expect(find.textContaining('we cannot place your lagna'), findsOneWidget); // said once
      expect(k('chart-add-time'), findsOneWidget);
      await tapKey(tester, const ValueKey('chart-add-city'));
      await tester.enterText(k('city-search'), 'lon');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tapKey(tester, ValueKey('city-${london.id}'));
      await tapKey(tester, const ValueKey('moon-choice-6'));
      await tapKey(tester, const ValueKey('moon-choice-confirm'));
      expect(api.lastSetPlace, {'id': 'p1', 'place': london.id, 'moon': 6});
    });

    testWidgets('what is missing is said once, in Hindi too', (tester) async {
      for (final (time, title) in [('07:45', 'पूरी कुंडली के लिए जन्म का शहर चाहिए'), (null, 'पूरी कुंडली के लिए जन्म का समय और शहर चाहिए')]) {
        final api = FakeApi()..profiles.add(BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-03-14', birthTime: time, moonSign: 4, placeApproximate: true));
        await pumpApp(tester, api: api, prefs: {...home, 'lang': 'hi'}, overrides: [phoneIn('GB')]);
        await tester.tap(k('tab-1'));
        await tester.pumpAndSettle();
        expect(find.text(title), findsOneWidget);
        expect(find.textContaining('के बिना हम'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a person saved like that cannot be matched and says why', (tester) async {
      final api = FakeApi()
        ..profiles.addAll(const [
          BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-03-14', birthTime: '07:45', moonSign: 4),
          BirthProfile(id: 'p2', label: 'Ravi', birthDate: '1995-01-02', birthTime: '08:00', placeApproximate: true),
        ]);
      await pumpApp(tester, api: api, prefs: home, overrides: [phoneIn('GB')]);
      final context = tester.element(k('tab-0'));
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MatchPage()));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(k('match-person-p2'), 200, scrollable: find.descendant(of: find.byType(MatchPage), matching: find.byType(Scrollable)).first);
      expect(find.text('Needs birth city'), findsOneWidget);
    });
  });

  group('prices', () {
    test('per month uses the currency\'s decimals and Play\'s own way of writing it; rupees stay whole', () {
      expect(const PaywallPrice(r'$39.99', 39.99, 'USD').perMonth('en'), r'$3.33');
      expect(const PaywallPrice(r'CA$49.99', 49.99, 'CAD').perMonth('en'), r'CA$4.17');
      expect(const PaywallPrice('AED 99.99', 99.99, 'AED').perMonth('en'), 'AED 8.33');
      expect(const PaywallPrice('¥4,800', 4800, 'JPY').perMonth('en'), '¥400');
      expect(const PaywallPrice('₹399.00', 399, 'INR').perMonth('en'), '₹33');
    });

    Future<void> cards(WidgetTester tester, {required bool abroad, PaywallPrice? yearly, String lang = 'en'}) async {
      tester.view.physicalSize = const Size(320 * 3, 640 * 3);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: PlanCards(s: Strings(lang), selected: 'yearly', onSelect: (_) {}, hasMonthly: true, hasYearly: true, monthly: null, yearly: yearly, loading: false, showPriceError: true, abroad: abroad),
        ),
      ));
      expect(tester.takeException(), isNull);
    }

    testWidgets('the free plan says Free outside India and ₹0 in India', (tester) async {
      await cards(tester, abroad: false, yearly: const PaywallPrice('₹399.00', 399, 'INR'));
      expect(find.text('₹0'), findsOneWidget);
      await cards(tester, abroad: true);
      expect(find.text('₹0'), findsNothing);
      expect(find.text('Free'), findsNWidgets(2)); // the plan's name and its price
      await cards(tester, abroad: false, yearly: const PaywallPrice(r'$39.99', 39.99, 'USD'), lang: 'hi'); // country unknown, but Play sells in dollars
      expect(find.text('₹0'), findsNothing);
      expect(find.text('मुफ़्त'), findsNWidgets(2));
    });
  });
}
