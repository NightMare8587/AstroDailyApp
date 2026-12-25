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
    expect(find.text('Where do you currently live?'), findsOneWidget);
    expect(find.text('This helps in getting correct information about sunrise and sunset.'), findsOneWidget);
    expect(find.textContaining('GeoNames'), findsNothing); // the data credit is not shown to the user
    expect(find.byKey(const ValueKey('city-skip')), findsNothing); // the city is needed: no way to skip it
    expect(find.textContaining('Skip'), findsNothing);
    expect(find.textContaining('New Delhi'), findsNothing);
  });

  testWidgets('the city step is in the middle of the screen', (tester) async {
    await onboardingAtCityStep(tester);
    final title = tester.getCenter(find.text('Where do you currently live?')).dy;
    final search = tester.getCenter(find.byKey(const ValueKey('city-search'))).dy;
    final middle = (title + search) / 2; // the middle of the block of title and search box
    expect(middle, closeTo(tester.view.physicalSize.height / tester.view.devicePixelRatio / 2, 140));
    expect(title, greaterThan(200)); // not up at the top
  });

  testWidgets('the city step is in Hindi when the phone is', (tester) async {
    await onboardingAtCityStep(tester, prefs: {'lang': 'hi'});
    expect(find.text('आप अभी कहाँ रहते हैं?'), findsOneWidget);
    expect(find.text('इससे सूर्योदय और सूर्यास्त की सही जानकारी मिलती है।'), findsOneWidget);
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
    expect(find.text('Where do you currently live?'), findsNothing);

    // a fresh launch with the saved settings goes straight to the card for Pune
    final api2 = await pumpApp(tester, prefs: {
      'rashi': 4,
      'home_place': '{"id":1259229,"name":"Pune","name_hi":"पुणे","state":"Maharashtra","district":"Pune Division"}',
    });
    expect(api2.calls.single.placeId, pune.id);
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
    expect(find.text('आप अभी कहाँ रहते हैं?'), findsOneWidget);
    await type(tester, 'पुणे');
    expect(api.searches, ['पुणे']);
    expect(find.text('पुणे, महाराष्ट्र'), findsOneWidget);
    expect(find.text('Pune Division'), findsNothing);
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
    await tester.tap(find.byKey(const ValueKey('tab-4')));
    await tester.pumpAndSettle();
    expect(find.text('Pune, Maharashtra'), findsOneWidget);
    await tapKey(tester, const ValueKey('me-city'));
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
    expect(find.textContaining('Cancer'), findsOneWidget);
  });

  test('place labels', () {
    expect(pune.label('en'), 'Pune, Maharashtra');
    expect(pune.label('hi'), 'पुणे, महाराष्ट्र');
    expect(const Place(id: 1, name: 'X').label('hi'), 'X'); // no Hindi name, no state
    expect(pune.detail(), 'Pune Division');
    expect(const Place(id: 1, name: 'Delhi', district: 'Delhi').detail(), isNull);
  });
}
