import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/auth/token_store.dart';
import 'package:astrodaily/core/config.dart';
import 'package:astrodaily/features/legal/legal_web_page.dart';
import 'package:astrodaily/features/auth/setup_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
      expect(find.textContaining('to continue.'), findsNothing); // no helper line under the button
      expect(continueEnabled(tester), isFalse);
    });

    testWidgets('Continue stays off until the date, the time (or "I don\'t know") and the place are all filled', (tester) async {
      final h = await openSetup(tester);
      expect(continueEnabled(tester), isFalse);
      await tester.tap(k('setup-continue'));
      await tester.pumpAndSettle();
      expect(h.api.lastSetup, isNull); // tapping it while off does nothing

      await type(tester, 'setup-dob', '14081996');
      expect(find.text('14 / 08 / 1996'), findsOneWidget); // formatted as typed
      expect(continueEnabled(tester), isFalse); // no time, no place
      await type(tester, 'setup-time', '0745');
      expect(find.text('07 : 45'), findsOneWidget);
      expect(continueEnabled(tester), isFalse); // still no place
      await completeBirthDetails(tester); // fills everything, including the place
      expect(continueEnabled(tester), isTrue);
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

      await type(tester, 'setup-time', '1375'); // hour 13 on a 12-hour clock
      await tester.tap(k('setup-first'));
      await tester.pump();
      expect(find.text('Enter a valid time, for example 07 : 45.'), findsOneWidget);
    });

    testWidgets('everything is saved in one request, names trimmed, time as 24-hour, then the app opens', (tester) async {
      final h = await openSetup(tester);
      await type(tester, 'setup-first', '  Asha ');
      await completeBirthDetails(tester, time: '0745');
      await tester.tap(k('gender-female'));
      await tester.pump();
      await tester.tap(k('setup-continue'));
      await tester.pumpAndSettle();
      expect(h.api.lastSetup, {
        'consent': null, 'language': null, 'home': null, 'first': 'Asha', 'last': 'Verma', 'dob': '1996-08-14',
        'gender': 'female', 'time': '07:45', 'place': pune.id, 'moon': null,
      });
      expect(h.api.log.where((l) => l == 'check'), isEmpty); // a known time needs no check
      expect(k('setup-title'), findsNothing);
      expect(k('tab-0'), findsOneWidget); // on to the app
    });

    testWidgets('AM and PM give the right 24-hour time', (tester) async {
      expect(parseTime12('12 : 30', pm: false), '00:30'); // half past midnight
      expect(parseTime12('12 : 30', pm: true), '12:30'); // half past noon
      expect(parseTime12('07 : 45', pm: true), '19:45');
      expect(parseTime12('11 : 59', pm: true), '23:59');
      expect(parseTime12('00 : 30', pm: false), isNull);
      expect(parseTime12('13 : 00', pm: false), isNull);
      expect(parseTime12('07 : 60', pm: false), isNull);
      expect(parseTime12('07 : 4', pm: false), isNull); // incomplete
      final h = await openSetup(tester);
      await completeBirthDetails(tester, time: '0745', pm: true);
      await tester.tap(k('setup-continue'));
      await tester.pumpAndSettle();
      expect(h.api.lastSetup!['time'], '19:45');
    });

    testWidgets('gender is optional: leaving it empty saves without one, and a second tap clears a choice', (tester) async {
      final h = await openSetup(tester);
      await completeBirthDetails(tester);
      await tester.tap(k('gender-male'));
      await tester.pump();
      await tester.tap(k('gender-male')); // tap again: cleared
      await tester.pump();
      await tester.tap(k('setup-continue'));
      await tester.pumpAndSettle();
      expect(h.api.lastSetup!['gender'], isNull);
      expect(h.api.account!.gender, isNull);
      expect(h.api.account!.onboarded, isTrue);
    });

    testWidgets('while saving, the fields lock, Continue shows Saving and cannot be tapped twice', (tester) async {
      final h = await openSetup(tester);
      h.api.holdSetup = Completer<void>();
      await completeBirthDetails(tester);
      await tester.tap(k('setup-continue'));
      await tester.pump();
      expect(find.text('Saving'), findsOneWidget);
      for (final key in ['setup-first', 'setup-dob', 'setup-time', 'setup-place']) {
        expect(tester.widget<TextField>(k(key)).enabled, isFalse, reason: key);
      }
      await tester.tap(k('setup-continue'), warnIfMissed: false);
      await tester.tap(k('gender-male'), warnIfMissed: false);
      await tester.pump();
      h.api.holdSetup!.complete();
      await tester.pumpAndSettle();
      expect(h.api.log.where((l) => l == 'setup'), hasLength(1));
      expect(h.api.account!.gender, isNull); // the chip tapped while saving did nothing
    });

    testWidgets('a failed save keeps what was typed, says so, and offers Try again', (tester) async {
      final h = await openSetup(tester);
      h.api.updateFails = true;
      await type(tester, 'setup-first', 'Asha');
      await completeBirthDetails(tester);
      await tester.tap(k('setup-continue'));
      await tester.pumpAndSettle();
      expect(k('setup-failed'), findsOneWidget);
      expect(find.text('Could not save. Check your connection and try again.'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('14 / 08 / 1996'), findsOneWidget); // nothing lost
      expect(find.text('07 : 45'), findsOneWidget);
      expect(find.text('Pune, Maharashtra'), findsOneWidget);
      expect(k('setup-title'), findsOneWidget);

      h.api.updateFails = false;
      await tapKey(tester, const ValueKey('setup-continue'));
      expect(k('setup-failed'), findsNothing);
      expect(k('tab-0'), findsOneWidget);
    });

    for (final lang in ['en', 'hi']) {
      testWidgets('what Meta is told is said by the button, fits 360 wide with the keyboard open, and links the Privacy Policy ($lang)', (tester) async {
        final a = FakeApi()..account = AppUser(id: 'u1', email: 'a@b.c', name: 'Asha Verma', language: lang);
        await pumpAuthApp(tester,
            prefs: {'lang': lang},
            api: a,
            store: MemoryTokenStore()..value = savedSession(a.account!),
            overrides: [legalPageBuilderProvider.overrideWithValue((title, url) => Scaffold(body: Text('$title $url')))]);
        tester.view.physicalSize = const Size(1080, 1920); // 360 x 640 dp; after pumpAuthApp, which sets its own size
        tester.view.viewInsets = const FakeViewPadding(bottom: 900); // a 300 dp keyboard
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
        await tester.ensureVisible(k('setup-continue'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final note = tester.getRect(k('meta-note'));
        final button = tester.getRect(k('setup-continue'));
        expect(note.left, greaterThanOrEqualTo(0));
        expect(note.right, lessThanOrEqualTo(360));
        expect(note.top, greaterThanOrEqualTo(0));
        expect(button.top - note.bottom, inInclusiveRange(0, 16)); // directly above the button
        expect(button.bottom, lessThanOrEqualTo(340)); // both above the keyboard
        final text = tester.widget<RichText>(find.descendant(of: k('meta-note'), matching: find.byType(RichText))).text.toPlainText();
        expect(text, contains('Meta'));
        expect(text, endsWith(lang == 'en' ? 'Privacy Policy' : 'गोपनीयता नीति'));
        // A real tap on a letter of the link. (tapOnText cannot aim at Devanagari here: the test font leaves gaps between the
        // letters, so walk along the link until the point is on one.)
        final paragraph = tester.renderObject<RenderParagraph>(find.descendant(of: k('meta-note'), matching: find.byType(RichText)));
        final link = lang == 'en' ? 'Privacy Policy' : 'गोपनीयता नीति';
        final points = [
          for (final box in paragraph.getBoxesForSelection(TextSelection(baseOffset: text.length - link.length, extentOffset: text.length)))
            for (var x = box.left + 1; x < box.right; x += 3) paragraph.localToGlobal(Offset(x, box.toRect().center.dy)),
        ];
        await tester.tapAt(points.firstWhere((p) => tester.hitTestOnBinding(p).path.any((e) => e.target is TextSpan)));
        await tester.pumpAndSettle();
        expect(find.textContaining(AppConfig.privacyUrl), findsOneWidget);
      });
    }

    testWidgets('with the keyboard open nothing overflows and the sky does not squeeze', (tester) async {
      await openSetup(tester);
      final before = tester.getSize(find.byKey(const ValueKey('sky')));
      tester.view.viewInsets = const FakeViewPadding(bottom: 900); // a 300 dp keyboard on an 800 dp screen
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(const ValueKey('sky'))), before);
      expect(find.byKey(const ValueKey('setup-continue')), findsOneWidget);
    });

    testWidgets('an already set-up account never sees it', (tester) async {
      await openSetup(tester, user: readyUser);
      expect(k('setup-title'), findsNothing);
      expect(k('tab-0'), findsOneWidget);
    });

    testWidgets('it is in Hindi when the phone is, and nothing overflows', (tester) async {
      await openSetup(tester, user: const AppUser(id: 'u1', email: 'a@b.c', name: 'Asha Verma', language: 'hi', consentVersion: '2026-11'), prefs: {'lang': 'hi'});
      expect(find.text('अपने बारे में थोड़ा बताइए'), findsOneWidget);
      expect(find.text('आगे बढ़ें'), findsOneWidget);
      expect(find.text('जन्म का समय'), findsOneWidget);
      expect(find.text('जन्म स्थान'), findsOneWidget);
      expect(find.text('मुझे अपने जन्म का समय नहीं पता'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'the language choice switches the page at once, keeps the typed name, and is saved with the new account',
      (tester) async {
        const user = AppUser(id: 'u1', email: 'a@b.c', name: 'Asha Verma');
        final h = await openSetup(tester, user: user);
        await type(tester, 'setup-first', 'Asha');
        await type(tester, 'setup-last', 'Verma');
        await tester.tap(k('setup-lang-hi'));
        await tester.pumpAndSettle();
        expect(find.text('अपने बारे में थोड़ा बताइए'), findsOneWidget);
        expect(
          tester.widget<TextField>(k('setup-first')).controller!.text,
          'Asha',
        );
        expect(
          tester.widget<TextField>(k('setup-last')).controller!.text,
          'Verma',
        );
        expect(
          h.api.log.where((l) => l.startsWith('update')),
          isEmpty,
        ); // no account yet: saved on setup
        await tester.tap(k('setup-lang-en'));
        await tester.pumpAndSettle();
        expect(find.text('Tell us a little about you'), findsOneWidget);
        expect(
          tester.widget<TextField>(k('setup-first')).controller!.text,
          'Asha',
        );
        await tester.tap(k('setup-lang-hi'));
        await tester.pumpAndSettle();

        await completeBirthDetails(tester);
        await tester.tap(k('setup-continue'));
        await tester.pumpAndSettle();
        expect(h.api.lastSetup!['language'], 'hi');
        expect(k('tab-0'), findsOneWidget);
      },
    );

    testWidgets(
      'a consented account switching language on setup saves it to the account at once',
      (tester) async {
        final h = await openSetup(tester, prefs: {'lang': 'en'});
        await tester.tap(k('setup-lang-hi'));
        await tester.pumpAndSettle();
        expect(h.api.log.where((l) => l.startsWith('update')), [
          'update:lang=hi',
        ]);
        expect(find.text('अपने बारे में थोड़ा बताइए'), findsOneWidget);
      },
    );
  });

  group('time of birth', () {
    testWidgets('"I don\'t know my birth time" dims the time field, says what happens, and needs no time', (tester) async {
      final h = await openSetup(tester);
      await completeBirthDetails(tester, unknownTime: true);
      expect(tester.widget<TextField>(k('setup-time')).enabled, isFalse);
      expect(k('setup-unknown-hint'), findsOneWidget);
      expect(find.text('We will suggest your Moon sign from your birth date and name.'), findsOneWidget);
      expect(continueEnabled(tester), isTrue); // no time needed
      await tester.tap(k('setup-time-unknown')); // untick: the time is needed again
      await tester.pump();
      expect(k('setup-unknown-hint'), findsNothing);
      expect(tester.widget<TextField>(k('setup-time')).enabled, isTrue);
      expect(continueEnabled(tester), isFalse);
      expect(h.api.log, isNot(contains('setup')));
    });

    testWidgets('a certain Moon sign is saved straight away, with no time and no question', (tester) async {
      final h = await openSetup(tester);
      h.api.checkResult = const MoonSignCheck(candidates: [11], needsChoice: false, moonSign: 11);
      await completeBirthDetails(tester, unknownTime: true);
      await tester.tap(k('setup-continue'));
      await tester.pumpAndSettle();
      expect(h.api.checks, [{'date': '1996-08-14', 'time': null, 'place': pune.id, 'name': 'Asha'}]);
      expect(h.api.lastSetup!['time'], isNull);
      expect(h.api.lastSetup!['moon'], isNull); // the server settles it
      expect(k('moon-choice-title'), findsNothing);
      expect(k('tab-0'), findsOneWidget);
    });

    testWidgets('a failed check says so on the setup page and saves nothing', (tester) async {
      final h = await openSetup(tester);
      h.api.checkFails = true;
      await completeBirthDetails(tester, unknownTime: true);
      await tester.tap(k('setup-continue'));
      await tester.pumpAndSettle();
      expect(k('setup-failed'), findsOneWidget);
      expect(h.api.log, isNot(contains('setup')));
      expect(k('setup-title'), findsOneWidget);
    });
  });

  group('place of birth', () {
    testWidgets(
      'typing shows matching places, picking one fills the field, typing again clears the choice',
      (tester) async {
        final h = await openSetup(tester);
        await completeBirthDetails(tester, pickPlace: false);
        expect(
          find.text('Used for your ascendant and time zone.'),
          findsOneWidget,
        );
        await tester.enterText(k('setup-place'), 'pun');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
        expect(h.api.searches, ['pun']);
        expect(k('place-${pune.id}'), findsOneWidget);
        expect(k('place-${punaura.id}'), findsOneWidget);
        expect(
          find.text('Used for your ascendant and time zone.'),
          findsNothing,
        ); // the list takes its place
        await tester.tap(k('place-${pune.id}'));
        await tester.pumpAndSettle();
        expect(find.text('Pune, Maharashtra'), findsOneWidget);
        expect(k('place-${pune.id}'), findsNothing); // the list is closed
        expect(continueEnabled(tester), isTrue);

        await tester.enterText(
          k('setup-place'),
          'Pune, Maharashtr',
        ); // editing means the earlier choice no longer stands
        await tester.pump();
        expect(continueEnabled(tester), isFalse);
      },
    );

    testWidgets(
      'fewer than two letters never calls the server; no match and errors each say what happened',
      (tester) async {
        final h = await openSetup(tester);
        await tester.enterText(k('setup-place'), 'p');
        await tester.pump(const Duration(milliseconds: 500));
        expect(h.api.searches, isEmpty);

        await tester.enterText(k('setup-place'), 'zzz');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
        expect(k('place-none'), findsOneWidget);

        h.api.searchFail = true;
        await tester.enterText(k('setup-place'), 'pune');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
        expect(k('place-error'), findsOneWidget);
      },
    );

    testWidgets(
      'it searches the Hindi names too, and shows Hindi place names',
      (tester) async {
        await openSetup(
          tester,
          user: const AppUser(
            id: 'u1',
            email: 'a@b.c',
            name: 'Asha Verma',
            language: 'hi',
            consentVersion: '2026-11',
          ),
          prefs: {'lang': 'hi'},
        );
        await tester.enterText(k('setup-place'), 'पुणे');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
        await tester.tap(k('place-${pune.id}'));
        await tester.pumpAndSettle();
        expect(find.text('पुणे, महाराष्ट्र'), findsOneWidget);
      },
    );
  });

  group('the two-sign question (unknown time, the Moon changed sign that day)',
      () {
    // Aries and Taurus, and the name "Asha" starts with A, which points to Aries.
    const two = MoonSignCheck(candidates: [1, 2], needsChoice: true, nameHint: NameHint(syllable: 'a', sign: 1));

    Future<Harness> toTheQuestion(WidgetTester tester, MoonSignCheck check) async {
      final h = await openSetup(tester);
      h.api.checkResult = check;
      await completeBirthDetails(tester, unknownTime: true);
      await tester.tap(k('setup-continue'));
      await tester.pumpAndSettle();
      return h;
    }

    testWidgets('shows both signs with the date, and pre-selects the one the name points to', (tester) async {
      final h = await toTheQuestion(tester, two);
      expect(k('moon-choice-title'), findsOneWidget);
      expect(find.text('Which is your Moon sign?'), findsOneWidget);
      expect(find.textContaining('14 August 1996'), findsOneWidget);
      expect(find.text('Aries'), findsWidgets);
      expect(find.text('Taurus'), findsWidgets);
      expect(find.text('Fits your name “A”'), findsOneWidget);
      expect(find.text('Confirm Aries'), findsOneWidget); // pre-selected
      expect(h.api.log, isNot(contains('setup'))); // nothing is saved until they confirm
    });

    testWidgets('confirming saves the chosen sign with the rest of the setup', (tester) async {
      final h = await toTheQuestion(tester, two);
      await tester.tap(k('moon-choice-2')); // they pick Taurus instead
      await tester.pump();
      expect(find.text('Confirm Taurus'), findsOneWidget);
      await tester.tap(k('moon-choice-confirm'));
      await tester.pumpAndSettle();
      expect(h.api.lastSetup!['moon'], 2);
      expect(h.api.lastSetup!['time'], isNull);
      expect(k('tab-0'), findsOneWidget);
      expect(analyticsLog.events.where((e) => e.startsWith('setup_step')), [
        'setup_step {step: birth_details}',
        'setup_step {step: moon_sign}',
        'setup_step {step: done}',
      ]);
    });

    testWidgets('going back saves nothing and leaves the form as it was', (tester) async {
      final h = await toTheQuestion(tester, two);
      await tester.binding.handlePopRoute(); // the phone's back button
      await tester.pumpAndSettle();
      expect(k('setup-title'), findsOneWidget);
      expect(h.api.log, isNot(contains('setup')));
      expect(find.text('14 / 08 / 1996'), findsOneWidget);
    });

    testWidgets('without a name hint nothing is selected and Confirm waits for a choice', (tester) async {
      final h = await toTheQuestion(tester, const MoonSignCheck(candidates: [4, 5], needsChoice: true));
      expect(k('moon-choice-fits'), findsNothing);
      expect(find.text('Confirm Cancer'), findsNothing);
      await tester.tap(k('moon-choice-confirm'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(h.api.log, isNot(contains('setup'))); // disabled until they choose
      await tester.tap(k('moon-choice-5'));
      await tester.pump();
      expect(find.text('Confirm Leo'), findsOneWidget);
      await tester.tap(k('moon-choice-confirm'));
      await tester.pumpAndSettle();
      expect(h.api.lastSetup!['moon'], 5);
    });

    testWidgets('it is in Hindi when the phone is', (tester) async {
      final h = await openSetup(tester, user: const AppUser(id: 'u1', email: 'a@b.c', name: 'Asha Verma', language: 'hi', consentVersion: '2026-11'), prefs: {'lang': 'hi'});
      h.api.checkResult = two;
      await completeBirthDetails(tester, unknownTime: true);
      await tester.tap(k('setup-continue'));
      await tester.pumpAndSettle();
      expect(find.text('आपकी चंद्र राशि कौन सी है?'), findsOneWidget);
      expect(find.text('मेष पक्का करें'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('the whole first run', () {
    testWidgets('launch, Google, setup (which records agreement), then the app', (tester) async {
      final h = await pumpAuthApp(tester, api: FakeApi()..loginResult = consentedNew.copyForTest(consent: false));
      expect(k('launch-title'), findsOneWidget);
      await tester.tap(k('sign-in'));
      await tester.pumpAndSettle();
      expect(find.text('Before we begin'), findsNothing); // no consent page: straight to setup
      expect(k('setup-title'), findsOneWidget);
      await completeBirthDetails(tester);
      await tester.tap(k('setup-continue'));
      await tester.pumpAndSettle();
      expect(k('tab-0'), findsOneWidget);
      expect(h.api.log.where((l) => l == 'setup'), hasLength(1)); // consent, language, city and details together
      expect(h.api.lastSetup!['consent'], '2026-11');
    });
  });
}

extension on AppUser {
  AppUser copyForTest({required bool consent}) => AppUser(
        id: id,
        email: email,
        name: name,
        consentVersion: consent ? consentVersion : null,
      );
}
