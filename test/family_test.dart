import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/auth/token_store.dart';
import 'package:astrodaily/core/state/auth.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:astrodaily/features/chart/match_page.dart';
import 'package:astrodaily/features/family/family_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

const me = BirthProfile(id: 'p1', label: 'Me', birthDate: '1990-01-02', birthTime: '07:45', placeName: 'Pune', placeId: 1259229, moonSign: 6);
const mum = BirthProfile(id: 'p2', label: 'Sunita', birthDate: '1962-05-03', birthTime: '06:10', placeName: 'Pune, Maharashtra',
    placeId: 1259229, moonSign: 3, relation: 'mother');
const dad = BirthProfile(id: 'p3', label: 'Ravi', birthDate: '1960-08-11', placeName: 'Pune, Maharashtra', placeId: 1259229, moonSign: 4);

Finder k(String key) => find.byKey(ValueKey(key));

Future<FakeApi> pump(WidgetTester tester, {List<BirthProfile> people = const [me], FakeApi? api, Widget home = const FamilyPage(),
    String lang = 'en', Size size = const Size(1080, 2400), double textScale = 1}) async {
  await initializeDateFormatting();
  SharedPreferences.setMockInitialValues({'city_asked': true, 'lang': lang});
  final sp = await SharedPreferences.getInstance();
  final a = api ?? FakeApi();
  a.account = readyUser;
  a.profiles.addAll(people);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
  final container = ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(sp),
      apiClientProvider.overrideWithValue(a),
      tokenStoreProvider.overrideWithValue(MemoryTokenStore()..value = savedSession(readyUser)),
      analyticsBackendProvider.overrideWithValue(analyticsLog = RecordingAnalytics()),
    ],
    child: MaterialApp(scaffoldMessengerKey: GlobalKey<ScaffoldMessengerState>(), home: home),
  );
  await tester.pumpWidget(container);
  await tester.pumpAndSettle();
  return a;
}

Future<void> tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(k(key));
  await tester.pumpAndSettle();
  await tester.tap(k(key));
  await tester.pumpAndSettle();
}

Future<void> pickDefault(WidgetTester tester, String key) async {
  await tap(tester, key);
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

Future<void> pickCity(WidgetTester tester) async {
  await tap(tester, 'birth-place');
  await tester.enterText(k('city-search'), 'pun');
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
  await tap(tester, 'city-${pune.id}');
}

Future<void> chooseRelation(WidgetTester tester, String relation) async {
  await tap(tester, 'person-relation');
  await tap(tester, 'relation-$relation');
}

void main() {
  testWidgets('empty: says so and offers to add; the user is not listed', (tester) async {
    await pump(tester);
    expect(k('family-empty'), findsOneWidget);
    expect(k('family-add'), findsOneWidget);
    expect(k('family-person-p1'), findsNothing);
  });

  testWidgets('lists people with relation, date and what is missing; never the user', (tester) async {
    await pump(tester, people: [me, mum, dad]);
    expect(find.text('Sunita'), findsOneWidget);
    expect(find.text('Mother · 3 May 1962'), findsOneWidget);
    expect(find.text('11 Aug 1960'), findsOneWidget);
    expect(find.text('Birth time not added'), findsOneWidget);
    expect(k('family-person-p1'), findsNothing);
    expect(k('family-delete-p1'), findsNothing);
  });

  testWidgets('delete asks first: cancel keeps, confirm removes', (tester) async {
    final api = await pump(tester, people: [me, mum]);
    await tap(tester, 'family-delete-p2');
    expect(find.text('Delete Sunita?'), findsOneWidget);
    await tap(tester, 'family-delete-cancel');
    expect(api.log.where((l) => l.startsWith('delete')), isEmpty);
    expect(k('family-person-p2'), findsOneWidget);
    await tap(tester, 'family-delete-p2');
    await tap(tester, 'family-delete-confirm');
    expect(api.log, contains('deleteProfile:p2'));
    expect(k('family-person-p2'), findsNothing);
    expect(k('family-empty'), findsOneWidget);
  });

  testWidgets('a failed delete keeps the person', (tester) async {
    final api = await pump(tester, people: [me, mum]);
    api.deleteProfileFails = true;
    await tap(tester, 'family-delete-p2');
    await tap(tester, 'family-delete-confirm');
    expect(k('family-person-p2'), findsOneWidget);
  });

  testWidgets('at ten people the page says so instead of offering to add', (tester) async {
    await pump(tester, people: [
      me,
      for (var i = 2; i <= 10; i++) BirthProfile(id: 'p$i', label: 'P$i', birthDate: '1990-01-01', birthTime: '10:00', placeName: 'Pune'),
    ]);
    expect(k('family-limit'), findsOneWidget);
    expect(find.text('You can save up to 10 people, including you. Delete someone to add another.'), findsOneWidget);
    expect(k('family-add'), findsNothing);
  });

  testWidgets('a 409 from the server shows the limit message', (tester) async {
    final api = await pump(tester);
    api.createOverLimit = true;
    await tap(tester, 'family-add');
    await tester.enterText(k('person-name'), 'Sunita');
    await chooseRelation(tester, 'mother');
    await pickDefault(tester, 'birth-date');
    await pickDefault(tester, 'birth-time');
    await pickCity(tester);
    await tap(tester, 'birth-save');
    expect(find.text('You can save up to 10 people, including you. Delete someone to add another.'), findsOneWidget);
  });

  testWidgets('add from My family asks the relation and saves it', (tester) async {
    final api = await pump(tester);
    await tap(tester, 'family-add');
    await tester.enterText(k('person-name'), 'Sunita');
    await pickDefault(tester, 'birth-date');
    await pickDefault(tester, 'birth-time');
    await pickCity(tester);
    await tap(tester, 'birth-save');
    expect(find.text('Choose how they are related to you.'), findsOneWidget);
    expect(api.lastCreate, isNull);
    await chooseRelation(tester, 'mother');
    await tap(tester, 'birth-save');
    expect(api.lastCreate, containsPair('relation', 'mother'));
    expect(api.lastCreate, containsPair('time', '12:00'));
    expect(find.textContaining('Mother · '), findsOneWidget);
    expect(analyticsLog.events.join(), isNot(contains('Sunita')));
    expect(analyticsLog.events.join(), isNot(contains('mother')));
  });

  testWidgets('unknown time with one possible sign saves without a time and asks nothing', (tester) async {
    final api = await pump(tester);
    await tap(tester, 'family-add');
    await tester.enterText(k('person-name'), 'Ravi');
    await chooseRelation(tester, 'father');
    await pickDefault(tester, 'birth-date');
    await tap(tester, 'person-no-time');
    await pickCity(tester);
    await tap(tester, 'birth-save');
    expect(api.checks.single, containsPair('time', null));
    expect(api.lastCreate, containsPair('time', null));
    expect(api.lastCreate!.containsKey('moon'), isFalse);
    expect(k('family-person-p2'), findsOneWidget);
  });

  testWidgets('unknown time with two possible signs asks which one; going back saves nothing', (tester) async {
    final api = await pump(tester);
    api.checkResult = const MoonSignCheck(candidates: [3, 4], needsChoice: true);
    await tap(tester, 'family-add');
    await tester.enterText(k('person-name'), 'Ravi');
    await chooseRelation(tester, 'father');
    await pickDefault(tester, 'birth-date');
    await tap(tester, 'person-no-time');
    await pickCity(tester);
    await tap(tester, 'birth-save');
    expect(find.text("Which is Ravi's Moon sign?"), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator)).pop(); // the phone's back button: this page has no bar
    await tester.pumpAndSettle();
    expect(api.lastCreate, isNull);
    await tap(tester, 'birth-save');
    await tap(tester, 'moon-choice-4');
    await tap(tester, 'moon-choice-confirm');
    expect(api.lastCreate, containsPair('moon', 4));
  });

  testWidgets('edit is pre-filled and sends only what changed', (tester) async {
    final api = await pump(tester, people: [me, mum]);
    await tap(tester, 'family-person-p2');
    expect(find.text('Sunita'), findsWidgets);
    expect(find.text('Mother'), findsOneWidget);
    expect(find.text('06:10'), findsOneWidget);
    expect(find.text('Pune, Maharashtra'), findsOneWidget);
    await tester.enterText(k('person-name'), 'Sunita Devi');
    await tap(tester, 'birth-save');
    expect(api.updates.single.$1, 'p2');
    expect(api.updates.single.$2, {'label': 'Sunita Devi'});
    expect(find.text('Sunita Devi'), findsOneWidget);
  });

  testWidgets('edit with nothing changed, or the same city picked again, sends nothing', (tester) async {
    final api = await pump(tester, people: [me, mum]);
    await tap(tester, 'family-person-p2');
    await pickCity(tester);
    await tap(tester, 'birth-save');
    expect(api.updates, isEmpty);
    expect(k('family-person-p2'), findsOneWidget);
  });

  testWidgets('edit: a name of Me is refused', (tester) async {
    final api = await pump(tester, people: [me, mum]);
    await tap(tester, 'family-person-p2');
    await tester.enterText(k('person-name'), 'me');
    await tap(tester, 'birth-save');
    expect(find.text('Choose a name other than Me.'), findsOneWidget);
    expect(api.updates, isEmpty);
  });

  testWidgets('edit: time to unknown asks for the sign when there are two', (tester) async {
    final api = await pump(tester, people: [me, mum]);
    api.checkResult = const MoonSignCheck(candidates: [3, 4], needsChoice: true);
    await tap(tester, 'family-person-p2');
    await tap(tester, 'person-no-time');
    await tap(tester, 'birth-save');
    await tap(tester, 'moon-choice-4');
    await tap(tester, 'moon-choice-confirm');
    expect(api.updates.single.$2, {'birth_time': null, 'moon_sign': 4});
  });

  testWidgets('edit: unknown to a known time', (tester) async {
    final api = await pump(tester, people: [me, dad]);
    await tap(tester, 'family-person-p3');
    await pickDefault(tester, 'birth-time');
    await tap(tester, 'birth-save');
    expect(api.updates.single.$2, {'birth_time': '12:00'});
    expect(api.checks, isEmpty);
  });

  testWidgets('edit: tapping the chosen relation again clears it', (tester) async {
    final api = await pump(tester, people: [me, mum]);
    await tap(tester, 'family-person-p2');
    await chooseRelation(tester, 'mother');
    await tap(tester, 'birth-save');
    expect(api.updates.single.$2, {'relation': null});
  });

  testWidgets('edit: a new birth place sends its id', (tester) async {
    const away = BirthProfile(id: 'p2', label: 'Sunita', birthDate: '1962-05-03', birthTime: '06:10', placeName: 'Delhi', placeId: 1273294);
    final api = await pump(tester, people: [me, away]);
    await tap(tester, 'family-person-p2');
    await pickCity(tester);
    await tap(tester, 'birth-save');
    expect(api.updates.single.$2, {'place_id': pune.id});
  });

  testWidgets('edit: an unknown time with a saved place that is gone asks for the place again', (tester) async {
    const gone = BirthProfile(id: 'p2', label: 'Sunita', birthDate: '1962-05-03', birthTime: '06:10', placeName: 'Old town');
    final api = await pump(tester, people: [me, gone]);
    await tap(tester, 'family-person-p2');
    await tap(tester, 'person-no-time');
    await tap(tester, 'birth-save');
    expect(find.text('Pick the birth place again.'), findsOneWidget);
    expect(api.updates, isEmpty);
    expect(api.checks, isEmpty);
  });

  group('adding before there is a "Me"', () {
    testWidgets('asks for your own details first, then opens the form for the person', (tester) async {
      final api = await pump(tester, people: const []);
      await tap(tester, 'family-add');
      expect(find.text('First add your own birth details. Then add your family.'), findsOneWidget);
      expect(k('person-name'), findsNothing);
      await pickDefault(tester, 'birth-date');
      await pickDefault(tester, 'birth-time');
      await pickCity(tester);
      await tap(tester, 'birth-save');
      expect(api.lastCreate, containsPair('label', 'Me'));
      expect(k('person-name'), findsOneWidget);
    });

    testWidgets('going back saves nothing', (tester) async {
      final api = await pump(tester, people: const []);
      await tap(tester, 'family-add');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(api.lastCreate, isNull);
      expect(k('person-name'), findsNothing);
      expect(k('family-add'), findsOneWidget);
    });

    testWidgets('older accounts see everyone they saved', (tester) async {
      await pump(tester, people: [mum, dad]);
      expect(k('family-person-p2'), findsOneWidget);
      expect(k('family-person-p3'), findsOneWidget);
      await tap(tester, 'family-add');
      expect(k('own-first'), findsOneWidget);
    });

    testWidgets('with a "Me" the form opens straight away', (tester) async {
      await pump(tester);
      await tap(tester, 'family-add');
      expect(k('own-first'), findsNothing);
      expect(k('person-name'), findsOneWidget);
    });
  });

  testWidgets('a missing or unknown relation shows nothing and is left alone', (tester) async {
    final json = {'id': 'p9', 'label': 'Asha', 'birth_date': '1990-01-01', 'birth_time': '10:00:00', 'place_name': 'Pune'};
    final old = BirthProfile.fromJson(json); // an older server: no relation key
    final newer = BirthProfile.fromJson({...json, 'id': 'p8', 'label': 'Neel', 'relation': 'cousin'});
    expect(old.relation, isNull);
    final api = await pump(tester, people: [me, old, newer]);
    expect(find.text('1 Jan 1990'), findsNWidgets(2));
    await tap(tester, 'family-person-p8');
    await tester.enterText(k('person-name'), 'Neel K');
    await tap(tester, 'birth-save');
    expect(api.updates.single.$2, {'label': 'Neel K'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('Compatibility: the time is still required, the relation is optional', (tester) async {
    final api = await pump(tester, home: const MatchPage());
    await tap(tester, 'match-add');
    expect(k('person-no-time'), findsNothing);
    expect(find.text('See our match'), findsOneWidget);
    await tester.enterText(k('person-name'), 'Priya');
    await pickDefault(tester, 'birth-date');
    await pickCity(tester);
    await tap(tester, 'birth-save');
    expect(k('birth-error'), findsOneWidget);
    expect(api.lastCreate, isNull);
    await pickDefault(tester, 'birth-time');
    await tap(tester, 'birth-save');
    expect(api.lastCreate, {'label': 'Priya', 'date': api.lastCreate!['date'], 'time': '12:00', 'place': pune.id});
  });

  testWidgets('Hindi at large text on a narrow phone has no overflow', (tester) async {
    await pump(tester, people: [me, mum, dad], lang: 'hi', size: const Size(960, 1920), textScale: 2);
    expect(tester.takeException(), isNull);
    await tap(tester, 'family-delete-p2');
    expect(tester.takeException(), isNull);
    await tap(tester, 'family-delete-cancel');
    await tap(tester, 'family-person-p3');
    expect(tester.takeException(), isNull);
    await tap(tester, 'person-relation');
    expect(tester.takeException(), isNull);
    await tap(tester, 'relation-grandparent');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Hindi empty state at large text has no overflow', (tester) async {
    await pump(tester, lang: 'hi', size: const Size(960, 1920), textScale: 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Me shows how many people are saved and opens My family', (tester) async {
    final api = FakeApi();
    api.profiles.addAll([me, mum, dad]);
    await pumpApp(tester, api: api);
    await tester.tap(k('tab-4'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(k('me-family'), 120, scrollable: find.byType(Scrollable).first);
    expect(find.descendant(of: k('me-family'), matching: find.text('2')), findsOneWidget);
    await tap(tester, 'me-family');
    expect(find.byType(FamilyPage), findsOneWidget);
  });
}
