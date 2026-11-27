import 'dart:async';

import 'package:astrodaily/core/api/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const wait = Duration(milliseconds: 400); // longer than the picker's debounce

Future<void> type(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const ValueKey('city-search')), text);
  await tester.pump(wait);
  await tester.pumpAndSettle();
}

/// First launch: Moon sign chosen, now the city step is showing.
Future<FakeApi> onboardingAtCityStep(WidgetTester tester, {Map<String, Object> prefs = const {}}) async {
  final api = await pumpApp(tester, prefs: {'city_asked': false, 'rashi': 4, ...prefs});
  expect(find.byKey(const ValueKey('city-search')), findsOneWidget);
  return api;
}

void main() {
  testWidgets('after the Moon sign the app asks for a city before showing the card', (tester) async {
    final api = await onboardingAtCityStep(tester);
    expect(api.calls, isEmpty);
    expect(find.text('Where are you?'), findsOneWidget);
    expect(find.textContaining('No location permission needed'), findsOneWidget);
    expect(find.text('Place data from GeoNames (CC BY 4.0)'), findsOneWidget);
  });

  testWidgets('searching and picking a city loads the card for that place and remembers it', (tester) async {
    final api = await onboardingAtCityStep(tester);
    await type(tester, 'pu');
    expect(api.searches, ['pu']);
    expect(find.text('Pune, Maharashtra'), findsOneWidget);
    expect(find.text('Pune Division'), findsOneWidget);
    expect(find.text('Punaura, Bihar'), findsOneWidget);

    await tester.tap(find.byKey(ValueKey('city-${pune.id}')));
    await tester.pumpAndSettle();
    expect(api.calls.single.placeId, pune.id);
    expect(find.text('Pune, Maharashtra'), findsOneWidget); // the chip on Today
    expect(find.text('Where are you?'), findsNothing);

    // a fresh launch with the saved settings goes straight to the card for Pune
    final api2 = await pumpApp(tester, prefs: {
      'rashi': 4,
      'home_place': '{"id":1259229,"name":"Pune","name_hi":"पुणे","state":"Maharashtra","district":"Pune Division"}',
    });
    expect(api2.calls.single.placeId, pune.id);
  });

  testWidgets('skip uses the default city and is not asked again', (tester) async {
    final api = await onboardingAtCityStep(tester);
    await tester.tap(find.byKey(const ValueKey('city-skip')));
    await tester.pumpAndSettle();
    expect(api.calls.single.placeId, isNull);
    expect(find.text('New Delhi'), findsWidgets);
    final api2 = await pumpApp(tester, prefs: {'rashi': 4}); // city_asked now defaults to true; check the stored flag path
    expect(api2.calls.single.placeId, isNull);
  });

  testWidgets('fewer than two letters never calls the server', (tester) async {
    final api = await onboardingAtCityStep(tester);
    await type(tester, 'p');
    expect(api.searches, isEmpty);
    expect(find.text('Type at least two letters.'), findsOneWidget);
  });

  testWidgets('typing quickly searches once, for the final text', (tester) async {
    final api = await onboardingAtCityStep(tester);
    final field = find.byKey(const ValueKey('city-search'));
    for (final t in ['pu', 'pun', 'pune']) {
      await tester.enterText(field, t);
      await tester.pump(const Duration(milliseconds: 100)); // faster than the debounce
    }
    await tester.pump(wait);
    await tester.pumpAndSettle();
    expect(api.searches, ['pune']);
    expect(find.text('Pune, Maharashtra'), findsOneWidget);
  });

  testWidgets('a slow answer for old text never replaces the newer results', (tester) async {
    final api = await onboardingAtCityStep(tester);
    api.held['pu'] = Completer<List<Place>>();
    await tester.enterText(find.byKey(const ValueKey('city-search')), 'pu');
    await tester.pump(wait); // search for "pu" starts and stays pending
    await type(tester, 'pun'); // the newer search answers straight away
    expect(find.text('Pune, Maharashtra'), findsOneWidget);
    expect(find.text('Punaura, Bihar'), findsOneWidget);

    api.held['pu']!.complete([delhi]); // the stale answer arrives late
    await tester.pumpAndSettle();
    expect(find.text('Delhi, Delhi'), findsNothing);
    expect(find.text('Pune, Maharashtra'), findsOneWidget);
  });

  testWidgets('no match and network errors each say what happened, and the search recovers', (tester) async {
    final api = await onboardingAtCityStep(tester);
    await type(tester, 'zz');
    expect(find.textContaining('No city found'), findsOneWidget);
    api.searchFail = true;
    await type(tester, 'pu');
    expect(find.textContaining('Could not search'), findsOneWidget);
    api.searchFail = false;
    await type(tester, 'pun');
    expect(find.text('Pune, Maharashtra'), findsOneWidget);
    expect(find.textContaining('Could not search'), findsNothing);
  });

  testWidgets('Hindi: searches by Hindi name and shows Hindi city names', (tester) async {
    final api = await onboardingAtCityStep(tester, prefs: {'lang': 'hi'});
    expect(find.text('आप कहाँ हैं?'), findsOneWidget);
    await type(tester, 'पुणे');
    expect(api.searches, ['पुणे']);
    expect(find.text('पुणे, Maharashtra'), findsOneWidget);
  });

  testWidgets('the city chip on Today opens the picker; choosing a city refreshes the card', (tester) async {
    final api = await pumpApp(tester, prefs: {'rashi': 4});
    expect(find.text('New Delhi'), findsOneWidget); // default city chip
    await tester.tap(find.byKey(const ValueKey('city-chip')));
    await tester.pumpAndSettle();
    expect(find.text('Use New Delhi instead'), findsNothing); // nothing to go back from yet
    await type(tester, 'pun');
    await tester.tap(find.byKey(ValueKey('city-${pune.id}')));
    await tester.pumpAndSettle();
    expect(api.calls.last.placeId, pune.id);
    expect(find.text('Pune, Maharashtra'), findsOneWidget);
  });

  testWidgets('Me shows the city, changes it, and can go back to the default', (tester) async {
    final api = await pumpApp(tester, prefs: {
      'rashi': 4,
      'home_place': '{"id":1259229,"name":"Pune","name_hi":"पुणे","state":"Maharashtra","district":"Pune Division"}',
    });
    await tester.tap(find.byKey(const ValueKey('tab-3')));
    await tester.pumpAndSettle();
    expect(find.text('Pune, Maharashtra'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('me-city')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('city-skip'))); // "Use New Delhi instead"
    await tester.pumpAndSettle();
    expect(find.text('New Delhi'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tab-0')));
    await tester.pumpAndSettle();
    expect(api.calls.last.placeId, isNull);
  });

  testWidgets('a damaged saved city does not stop the app starting', (tester) async {
    final api = await pumpApp(tester, prefs: {'rashi': 4, 'home_place': '{not json'});
    expect(api.calls.single.placeId, isNull);
    expect(find.text('Cancer'), findsOneWidget);
  });

  test('place labels', () {
    expect(pune.label('en'), 'Pune, Maharashtra');
    expect(pune.label('hi'), 'पुणे, Maharashtra');
    expect(const Place(id: 1, name: 'X').label('hi'), 'X'); // no Hindi name, no state
    expect(pune.detail(), 'Pune Division');
    expect(const Place(id: 1, name: 'Delhi', district: 'Delhi').detail(), isNull);
  });
}
