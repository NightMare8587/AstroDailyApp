import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/auth/token_store.dart';
import 'package:astrodaily/features/auth/setup_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Agreed to the terms, but has not done the setup page. Google gave "Asha Verma".
const consentedNew = AppUser(id: 'u1', email: 'asha@example.com', name: 'Asha Verma', consentVersion: '2026-11');

Future<Harness> openSetup(WidgetTester tester, {AppUser user = consentedNew, Map<String, Object> prefs = const {}, FakeApi? api}) {
  final a = api ?? FakeApi();
  a.account = user;
  return pumpAuthApp(tester, prefs: prefs, api: a, store: MemoryTokenStore()..value = savedSession(user));
}

Finder k(String key) => find.byKey(ValueKey(key));

Future<void> type(WidgetTester tester, String key, String text) async {
  await tester.enterText(k(key), text);
  await tester.pump();
}

/// Is the Continue button live? (Its colour is the only visible difference, so read the semantics.)
bool continueEnabled(WidgetTester tester) => tester.getSemantics(k('setup-continue')).flagsCollection.isEnabled == Tristate.isTrue;

void main() {
  group('parseDob', () {
    final today = DateTime(2026, 11, 28);
    test('a real date', () {
      final r = parseDob('14 / 08 / 1996', today: today);
      expect(r.problem, DobProblem.none);
      expect(isoDate(r.date!), '1996-08-14');
    });
    test('typed digits without separators work too', () => expect(parseDob('14081996', today: today).date, DateTime(1996, 8, 14)));
    test('too short is incomplete', () => expect(parseDob('14 / 08', today: today).problem, DobProblem.incomplete));
    test('empty is incomplete', () => expect(parseDob('', today: today).problem, DobProblem.incomplete));
    test('a day that does not exist is invalid (31 February, month 13)', () {
      expect(parseDob('31 / 02 / 1996', today: today).problem, DobProblem.invalid);
      expect(parseDob('10 / 13 / 1996', today: today).problem, DobProblem.invalid);
      expect(parseDob('00 / 01 / 1996', today: today).problem, DobProblem.invalid);
    });
    test('the future is refused, today is allowed', () {
      expect(parseDob('29 / 11 / 2026', today: today).problem, DobProblem.future);
      expect(parseDob('28 / 11 / 2026', today: today).problem, DobProblem.none);
    });
    test('before 1900 is invalid, matching the server', () {
      expect(parseDob('31 / 12 / 1899', today: today).problem, DobProblem.invalid);
      expect(parseDob('01 / 01 / 1900', today: today).problem, DobProblem.none);
    });
    test('29 February only in a leap year', () {
      expect(parseDob('29 / 02 / 2000', today: today).problem, DobProblem.none);
      expect(parseDob('29 / 02 / 2001', today: today).problem, DobProblem.invalid);
    });
  });

  group('DobFormatter', () {
    String fmt(String typed) => DobFormatter().formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: typed)).text;
    test('adds the separators as digits come in', () {
      expect(fmt('1'), '1');
      expect(fmt('14'), '14');
      expect(fmt('140'), '14 / 0');
      expect(fmt('14081996'), '14 / 08 / 1996');
    });
    test('drops letters and extra digits', () {
      expect(fmt('1a4b'), '14');
      expect(fmt('140819961234'), '14 / 08 / 1996');
    });
  });

  group('the setup page', () {
    testWidgets('a signed-in person without setup lands here, with Google\'s name filled in', (tester) async {
      await openSetup(tester);
      expect(k('setup-title'), findsOneWidget);
      expect(find.text('Tell us a little about you'), findsOneWidget);
      expect(tester.widget<TextField>(k('setup-first')).controller!.text, 'Asha');
      expect(tester.widget<TextField>(k('setup-last')).controller!.text, 'Verma');
      expect(find.byKey(const ValueKey('tab-0')), findsNothing); // the app waits until this is done
    });

    testWidgets('a three-part Google name keeps the rest as the last name', (tester) async {
      await openSetup(tester, user: const AppUser(id: 'u1', email: 'a@b.c', name: 'Asha Devi Verma', consentVersion: '2026-11'));
      expect(tester.widget<TextField>(k('setup-first')).controller!.text, 'Asha');
      expect(tester.widget<TextField>(k('setup-last')).controller!.text, 'Devi Verma');
    });

    testWidgets('no Google name: both names start empty', (tester) async {
      await openSetup(tester, user: const AppUser(id: 'u1', email: 'a@b.c', consentVersion: '2026-11'));
      expect(tester.widget<TextField>(k('setup-first')).controller!.text, '');
      expect(find.text('Add your name and birth date to continue.'), findsOneWidget);
      expect(continueEnabled(tester), isFalse);
    });

    testWidgets('Continue stays off until the birth date is valid, and says what is missing', (tester) async {
      final h = await openSetup(tester);
      expect(continueEnabled(tester), isFalse);
      expect(find.text('Add your birth date to continue.'), findsOneWidget);
      await tester.tap(k('setup-continue'));
      await tester.pumpAndSettle();
      expect(h.api.lastUpdate, isNull); // tapping it while off does nothing

      await type(tester, 'setup-dob', '14081996');
      expect(find.text('14 / 08 / 1996'), findsOneWidget); // formatted as typed
      expect(continueEnabled(tester), isTrue);
      expect(find.byKey(const ValueKey('setup-missing')), findsNothing);
    });

    testWidgets('errors show after the person leaves a field, with a message that says how to fix it', (tester) async {
      await openSetup(tester);
      await type(tester, 'setup-last', '');
      expect(find.text('Enter your last name.'), findsNothing); // not while they are still in the form for the first time
      await tester.tap(k('setup-first')); // moving on from the last name field
      await tester.pump();
      expect(find.text('Enter your last name.'), findsOneWidget);

      await type(tester, 'setup-dob', '14082999');
      await tester.tap(k('setup-first'));
      await tester.pump();
      expect(find.text('Birth date cannot be in the future.'), findsOneWidget);
      expect(continueEnabled(tester), isFalse);

      await type(tester, 'setup-dob', '31021996');
      expect(find.text('Enter a valid birth date.'), findsOneWidget);
      await type(tester, 'setup-dob', '1408');
      expect(find.text('Enter the full date as DD / MM / YYYY.'), findsOneWidget);
    });

    testWidgets('names are trimmed and saved with the birth date and gender, then the app opens', (tester) async {
      final h = await openSetup(tester);
      await type(tester, 'setup-first', '  Asha ');
      await type(tester, 'setup-dob', '14081996');
      await tester.tap(k('gender-female'));
      await tester.pump();
      await tester.tap(k('setup-continue'));
      await tester.pumpAndSettle();
      expect(h.api.lastUpdate!['first'], 'Asha');
      expect(h.api.lastUpdate!['last'], 'Verma');
      expect(h.api.lastUpdate!['dob'], '1996-08-14');
      expect(h.api.lastUpdate!['gender'], 'female');
      expect(k('setup-title'), findsNothing);
      expect(k('tab-0'), findsOneWidget); // on to the app
    });

    testWidgets('gender is optional: leaving it empty saves without one, and a second tap clears a choice', (tester) async {
      final h = await openSetup(tester);
      await type(tester, 'setup-dob', '14081996');
      await tester.tap(k('gender-male'));
      await tester.pump();
      await tester.tap(k('gender-male')); // tap again: cleared
      await tester.pump();
      await tester.tap(k('setup-continue'));
      await tester.pumpAndSettle();
      expect(h.api.log.where((l) => l.startsWith('update')).last, contains('gender=null'));
      expect(h.api.lastUpdate!['gender'], isNull);
      expect(h.api.account!.gender, isNull);
      expect(h.api.account!.onboarded, isTrue);
    });

    testWidgets('while saving, the fields lock, Continue shows Saving and cannot be tapped twice', (tester) async {
      final h = await openSetup(tester);
      h.api.holdUpdate = Completer<void>();
      await type(tester, 'setup-dob', '14081996');
      await tester.tap(k('setup-continue'));
      await tester.pump();
      expect(find.text('Saving'), findsOneWidget);
      expect(tester.widget<TextField>(k('setup-first')).enabled, isFalse);
      expect(tester.widget<TextField>(k('setup-dob')).enabled, isFalse);
      await tester.tap(k('setup-continue'), warnIfMissed: false);
      await tester.tap(k('gender-male'), warnIfMissed: false);
      await tester.pump();
      h.api.holdUpdate!.complete();
      await tester.pumpAndSettle();
      expect(h.api.log.where((l) => l.startsWith('update')), hasLength(1));
      expect(h.api.account!.gender, isNull); // the chip tapped while saving did nothing
    });

    testWidgets('a failed save keeps what was typed, says so, and offers Try again', (tester) async {
      final h = await openSetup(tester);
      h.api.updateFails = true;
      await type(tester, 'setup-first', 'Asha');
      await type(tester, 'setup-dob', '14081996');
      await tester.tap(k('setup-continue'));
      await tester.pumpAndSettle();
      expect(k('setup-failed'), findsOneWidget);
      expect(find.text('Could not save. Check your connection and try again.'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('14 / 08 / 1996'), findsOneWidget); // nothing lost
      expect(k('setup-title'), findsOneWidget);

      h.api.updateFails = false;
      await tester.tap(k('setup-continue'));
      await tester.pumpAndSettle();
      expect(k('setup-failed'), findsNothing);
      expect(k('tab-0'), findsOneWidget);
    });

    testWidgets('an already set-up account never sees it', (tester) async {
      await openSetup(tester, user: readyUser);
      expect(k('setup-title'), findsNothing);
      expect(k('tab-0'), findsOneWidget);
    });

    testWidgets('it is in Hindi when the phone is', (tester) async {
      await openSetup(tester, user: const AppUser(id: 'u1', email: 'a@b.c', name: 'Asha Verma', language: 'hi', consentVersion: '2026-11'), prefs: {'lang': 'hi'});
      expect(find.text('अपने बारे में थोड़ा बताइए'), findsOneWidget);
      expect(find.text('आगे बढ़ें'), findsOneWidget);
      expect(find.text('आगे बढ़ने के लिए जन्म तिथि भरें।'), findsOneWidget);
    });
  });

  group('the whole first run', () {
    testWidgets('launch, Google, consent, setup, then the app', (tester) async {
      final h = await pumpAuthApp(tester, api: FakeApi()..loginResult = consentedNew.copyForTest(consent: false));
      expect(k('launch-title'), findsOneWidget);
      await tester.tap(k('sign-in'));
      await tester.pumpAndSettle();
      expect(find.text('Before we begin'), findsOneWidget);
      await tester.tap(k('consent-accept'));
      await tester.pumpAndSettle();
      expect(k('setup-title'), findsOneWidget);
      await type(tester, 'setup-dob', '14081996');
      await tester.tap(k('setup-continue'));
      await tester.pumpAndSettle();
      expect(k('tab-0'), findsOneWidget);
      expect(h.api.log.where((l) => l.startsWith('update')).length, 3); // consent, language and city, setup
    });
  });
}

extension on AppUser {
  AppUser copyForTest({required bool consent}) => AppUser(id: id, email: email, name: name, consentVersion: consent ? consentVersion : null);
}
