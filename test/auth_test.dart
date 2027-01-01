import 'dart:async';

import 'package:astrodaily/core/auth/token_store.dart';
import 'package:astrodaily/core/config.dart';
import 'package:astrodaily/features/legal/legal_web_page.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/api/chat.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const newUser = AppUser(id: 'u1', email: 'asha@example.com', name: 'Asha Verma');
const consentedUser = readyUser;
const puneJson = '{"id":1259229,"name":"Pune","name_hi":"पुणे","state":"Maharashtra","district":"Pune Division"}';
const me = ValueKey('tab-4');

Future<void> goToMe(WidgetTester tester) => tapKey(tester, me);

AppUser consentedIn(String lang, {Place? home}) => AppUser(
    id: 'u1', email: 'asha@example.com', name: 'Asha Verma', firstName: 'Asha', lastName: 'Verma', dateOfBirth: '1990-01-02', onboarded: true,
    language: lang, consentVersion: '2026-11', homePlace: home);

/// Launches already signed in (a session saved from an earlier launch), with the server agreeing.
Future<Harness> launchSignedIn(WidgetTester tester, AppUser user, {Map<String, Object> prefs = const {'rashi': 4}, bool withProfile = false}) {
  final api = FakeApi()..account = user;
  if (withProfile) api.profiles.add(const BirthProfile(id: 'p1', label: 'Me', birthDate: '1990-05-15', birthTime: '10:00', placeName: 'Pune, Maharashtra'));
  final store = MemoryTokenStore()..value = savedSession(user);
  return pumpAuthApp(tester, prefs: prefs, api: api, store: store);
}

void main() {
  group('signing in', () {
    testWidgets('signed out: the launch screen is all there is, and nothing is sent to the server', (tester) async {
      final h = await pumpAuthApp(tester, prefs: {'rashi': 4});
      expect(find.byKey(const ValueKey('launch-title')), findsOneWidget);
      expect(find.byKey(const ValueKey('sign-in')), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.byKey(const ValueKey('tab-0')), findsNothing); // the app itself is behind the sign-in
      expect(h.api.log, isEmpty);
    });

    testWidgets('closing the Google picker is not an error', (tester) async {
      final h = await pumpAuthApp(tester, prefs: {'rashi': 4}, google: FakeGoogle()..token = null);
      await tapKey(tester, const ValueKey('sign-in'));
      expect(h.google.signIns, 1);
      expect(h.api.log, isEmpty); // nothing was sent to our server
      expect(find.byKey(const ValueKey('sign-in-problem')), findsNothing);
      expect(find.byKey(const ValueKey('sign-in')), findsOneWidget);
    });

    testWidgets('failures say what happened: Google, our server, and no connection', (tester) async {
      final google = FakeGoogle()..fails = true;
      final api = FakeApi();
      await pumpAuthApp(tester, prefs: {'rashi': 4}, google: google, api: api);
      await tapKey(tester, const ValueKey('sign-in'));
      expect(find.text('Could not sign in. Please try again.'), findsOneWidget);

      google.fails = false;
      api.loginOffline = true;
      await tapKey(tester, const ValueKey('sign-in'));
      expect(find.text('No connection. Check your internet and try again.'), findsOneWidget);

      api.loginOffline = false;
      api.loginFails = true;
      await tapKey(tester, const ValueKey('sign-in'));
      expect(find.text('Could not sign in. Please try again.'), findsOneWidget);
    });

    testWidgets('a successful sign-in sends the Google token and shows the account', (tester) async {
      final h = await pumpAuthApp(tester, prefs: {'rashi': 4}, api: FakeApi()..loginResult = consentedUser);
      await tapKey(tester, const ValueKey('sign-in'));
      expect(h.api.log.first, 'login:google-token-1');
      expect(find.byKey(const ValueKey('sign-in')), findsNothing); // the launch screen is gone
      await goToMe(tester);
      expect(find.text('Asha'), findsOneWidget);
      expect(find.text('asha@example.com'), findsOneWidget);
    });

    testWidgets('signing in twice quickly sends one login', (tester) async {
      final h = await pumpAuthApp(tester, prefs: {'rashi': 4}, api: FakeApi()..loginResult = consentedUser);
      await tester.tap(find.byKey(const ValueKey('sign-in')));
      await tester.tap(find.byKey(const ValueKey('sign-in')), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(h.api.log.where((l) => l.startsWith('login')).length, 1);
    });
  });

  group('agreeing to the terms', () {
    // There is no separate consent page. The launch screen says "By continuing you agree", and the first save on the
    // setup page records it, together with the phone's language and city.
    Future<Harness> signInNewUser(WidgetTester tester, {Map<String, Object>? prefs}) async {
      final h = await pumpAuthApp(tester, prefs: prefs ?? {'rashi': 4, 'home_place': puneJson, 'lang': 'en'}, api: FakeApi()..loginResult = newUser);
      await tapKey(tester, const ValueKey('sign-in'));
      return h;
    }

    testWidgets('a new account goes straight to the setup page, with no consent page in between', (tester) async {
      await signInNewUser(tester);
      expect(find.text('Before we begin'), findsNothing);
      expect(find.byKey(const ValueKey('setup-title')), findsOneWidget);
      expect(find.byKey(const ValueKey('tab-0')), findsNothing); // the app waits until setup is done
    });

    testWidgets('nothing is recorded until the person taps Continue; then consent, language, city and details go in one request', (tester) async {
      final h = await signInNewUser(tester);
      expect(h.api.log, isNot(contains('setup')));
      expect(h.api.account!.consentVersion, isNull);
      expect(analyticsLog.events, isEmpty);
      await completeBirthDetails(tester);
      await tester.tap(find.byKey(const ValueKey('setup-continue')));
      await tester.pumpAndSettle();
      expect(h.api.log.where((l) => l == 'setup'), hasLength(1));
      expect(h.api.lastSetup, {
        'consent': '2026-11', 'language': 'en', 'home': 1259229, 'first': 'Asha', 'last': 'Verma', 'dob': '1996-08-14',
        'gender': null, 'time': '07:45', 'place': pune.id, 'moon': null,
      });
      expect(h.api.account!.consentVersion, '2026-11');
      expect(find.byKey(const ValueKey('tab-0')), findsOneWidget);
      expect(analyticsLog.events.where((e) => e.startsWith('setup_step')), [
        'setup_step {step: birth_details}',
        'setup_step {step: done}',
      ]);
      expect(analyticsLog.props['birth_details'], 'yes');
    });

    testWidgets('if saving fails, nothing is recorded as agreed, and the retry records it', (tester) async {
      final h = await signInNewUser(tester);
      h.api.updateFails = true;
      await completeBirthDetails(tester);
      await tester.tap(find.byKey(const ValueKey('setup-continue')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('setup-failed')), findsOneWidget);
      expect(h.api.account!.consentVersion, isNull);
      h.api.updateFails = false;
      await tapKey(tester, const ValueKey('setup-continue'));
      await tester.pumpAndSettle();
      expect(h.api.account!.consentVersion, '2026-11');
      expect(find.byKey(const ValueKey('tab-0')), findsOneWidget);
    });

    testWidgets('an unconsented saved session lands on the setup page at launch', (tester) async {
      await launchSignedIn(tester, newUser);
      expect(find.byKey(const ValueKey('setup-title')), findsOneWidget);
    });

    testWidgets('someone who already agreed earlier is only asked for the details, and consent is not sent again', (tester) async {
      final user = AppUser(id: 'u1', email: 'asha@example.com', name: 'Asha Verma', consentVersion: '2026-11');
      final h = await launchSignedIn(tester, user);
      await completeBirthDetails(tester);
      await tester.tap(find.byKey(const ValueKey('setup-continue')));
      await tester.pumpAndSettle();
      expect(h.api.lastSetup!['consent'], isNull);
      expect(h.api.lastSetup!['language'], isNull);
    });

    testWidgets('the ? on the setup page opens the data page; I understood just closes it and records nothing', (tester) async {
      final h = await signInNewUser(tester);
      await tester.tap(find.byKey(const ValueKey('setup-info')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('data-use-title')), findsOneWidget);
      expect(find.text('Before we begin'), findsOneWidget);
      expect(find.textContaining('processed by Google Gemini'), findsOneWidget);
      expect(find.textContaining('not saved'), findsOneWidget);
      expect(find.textContaining('delete your account'), findsOneWidget);
      expect(find.text('I understood'), findsOneWidget);
      // one button only: no "agree" and no "sign out"
      expect(find.text('I agree'), findsNothing);
      expect(find.text('Sign out'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('data-use-ok')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('data-use-title')), findsNothing);
      expect(find.byKey(const ValueKey('setup-title')), findsOneWidget); // back on the setup page
      expect(h.api.log, isNot(contains('setup')));
      expect(h.api.account!.consentVersion, isNull);
    });

    testWidgets('the data page is in Hindi when the phone is', (tester) async {
      await signInNewUser(tester, prefs: {'rashi': 4, 'lang': 'hi'});
      await tester.tap(find.byKey(const ValueKey('setup-info')));
      await tester.pumpAndSettle();
      expect(find.text('शुरू करने से पहले'), findsOneWidget);
      expect(find.textContaining('फ़ोटो'), findsOneWidget);
      expect(find.text('समझ गए'), findsOneWidget);
    });

    for (final lang in ['en', 'hi']) {
      testWidgets('the data page says what Meta is told, fits a 360 wide phone and opens the Privacy Policy ($lang)', (tester) async {
        await pumpAuthApp(
          tester,
          prefs: {'rashi': 4, 'home_place': puneJson, 'lang': lang},
          api: FakeApi()..loginResult = newUser,
          overrides: [legalPageBuilderProvider.overrideWithValue((title, url) => Scaffold(body: Text('$title $url')))],
        );
        await tapKey(tester, const ValueKey('sign-in'));
        tester.view.physicalSize = const Size(1080, 1920); // 360 x 640 dp; after pumpAuthApp, which sets its own size
        await tester.pumpAndSettle();
        await tapKey(tester, const ValueKey('setup-info'));
        expect(find.textContaining('Meta (Facebook)'), findsOneWidget);
        expect(tester.getSize(find.byKey(const ValueKey('data-use-title'))).width, lessThanOrEqualTo(360));
        expect(tester.takeException(), isNull); // nothing overflows
        await tester.tap(find.byKey(const ValueKey('data-use-privacy')));
        await tester.pumpAndSettle();
        expect(find.textContaining(AppConfig.privacyUrl), findsOneWidget);
      });
    }
  });

  group('birth details and the personal card', () {
    testWidgets('signed in without a profile: banner, form, save, then the personal card', (tester) async {
      final h = await launchSignedIn(tester, consentedUser, prefs: {'rashi': 4, 'home_place': puneJson});
      expect(find.byKey(const ValueKey('add-birth-banner')), findsOneWidget);
      expect(find.byKey(const ValueKey('personal-tag')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('add-birth-banner')));
      await tester.pumpAndSettle();
      // save with nothing chosen
      await tester.tap(find.byKey(const ValueKey('birth-save')));
      await tester.pumpAndSettle();
      expect(find.text('Please choose the date, time and place.'), findsOneWidget);
      expect(h.api.lastCreate, isNull);

      await tester.tap(find.byKey(const ValueKey('birth-date')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK')); // accepts the proposed date
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('birth-time')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('birth-place')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('city-search')), 'pun');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('city-${pune.id}')));
      await tester.pumpAndSettle();
      expect(find.text('Pune, Maharashtra'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('birth-save')));
      await tester.pumpAndSettle();
      final year = DateTime.now().year - 30;
      expect(h.api.lastCreate, {'label': 'Me', 'date': '$year-01-01', 'time': '12:00', 'place': pune.id});
      // back on Today, now the personal card
      expect(find.byKey(const ValueKey('personal-tag')), findsOneWidget);
      expect(find.byKey(const ValueKey('add-birth-banner')), findsNothing);
      expect(h.api.log, contains('myCard'));
      expect(h.api.lastPersonalCall!.placeId, pune.id); // the home city still decides the times
    });

    testWidgets('a rejected profile shows an error and keeps what was typed', (tester) async {
      final api = FakeApi()..account = consentedUser..createFails = true;
      await pumpAuthApp(tester, prefs: {'rashi': 4}, api: api, store: MemoryTokenStore()..value = savedSession(consentedUser));
      await tester.tap(find.byKey(const ValueKey('add-birth-banner')));
      await tester.pumpAndSettle();
      for (final k in ['birth-date', 'birth-time']) {
        await tester.tap(find.byKey(ValueKey(k)));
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
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('birth-error')), findsOneWidget);
      expect(find.text('12:00'), findsOneWidget); // still filled in
      expect(find.byKey(const ValueKey('personal-tag')), findsNothing);
    });

    testWidgets('an unconsented or signed-out person never sees the banner', (tester) async {
      await pumpAuthApp(tester, prefs: {'rashi': 4});
      expect(find.byKey(const ValueKey('add-birth-banner')), findsNothing);
    });
  });

  group('returning to the app', () {
    testWidgets('a saved session opens straight to the personal card, with the account\'s language and city', (tester) async {
      final h = await launchSignedIn(tester, consentedIn('hi', home: pune), withProfile: true);
      expect(find.text('आज'), findsWidgets); // the account says Hindi, though the phone had English
      expect(h.api.lastPersonalCall!.lang, 'hi');
      expect(h.api.lastPersonalCall!.placeId, pune.id);
      expect(find.text('पुणे, महाराष्ट्र'), findsOneWidget);
      expect(find.byKey(const ValueKey('personal-tag')), findsOneWidget);
      expect(h.api.log.where((l) => l.startsWith('update')), isEmpty); // adopting does not write it straight back
    });

    testWidgets('a session the server rejects signs the person out and forgets it', (tester) async {
      final api = FakeApi()..account = consentedUser..meFails401 = true;
      final store = MemoryTokenStore()..value = savedSession(consentedUser);
      await pumpAuthApp(tester, prefs: {'rashi': 4}, api: api, store: store);
      expect(store.value, isNull);
      expect(find.byKey(const ValueKey('sign-in')), findsOneWidget); // asked to sign in again
    });

    testWidgets('offline at launch keeps the saved account instead of signing out', (tester) async {
      final api = FakeApi()..account = consentedUser..meOffline = true;
      final store = MemoryTokenStore()..value = savedSession(consentedUser);
      await pumpAuthApp(tester, prefs: {'rashi': 4}, api: api, store: store);
      await goToMe(tester);
      expect(find.byKey(const ValueKey('account-name')), findsOneWidget);
      expect(store.value, isNotNull);
    });
  });

  group('account actions', () {
    testWidgets('the help desk opens an email to support with who you are and what phone this is', (tester) async {
      final desk = FakeHelpDesk();
      await pumpAuthApp(tester, prefs: {'rashi': 4}, api: FakeApi()..account = consentedUser, store: MemoryTokenStore()..value = savedSession(consentedUser), overrides: [helpDeskProvider.overrideWithValue(desk)]);
      await goToMe(tester);
      await tapKey(tester, const ValueKey('me-help'));
      expect(desk.subject, 'Help/Support');
      expect(desk.body, contains('Name: Asha'));
      expect(desk.body, contains('Email: asha@example.com'));
      expect(desk.body, contains('Device: Test Phone 1, Android 15 (API 35)'));
      expect(desk.body, contains('User ID: u1'));
    });

    testWidgets('with no mail app the help desk says where to write', (tester) async {
      await pumpAuthApp(tester, prefs: {'rashi': 4}, api: FakeApi()..account = consentedUser, store: MemoryTokenStore()..value = savedSession(consentedUser), overrides: [helpDeskProvider.overrideWithValue(FakeHelpDesk(hasMailApp: false))]);
      await goToMe(tester);
      await tapKey(tester, const ValueKey('me-help'));
      expect(find.byKey(const ValueKey('help-no-mail')), findsOneWidget);
      expect(find.textContaining('support@astrodaily.co.in'), findsOneWidget);
    });

    testWidgets('sign out asks first, and tells the server which phone to stop messaging', (tester) async {
      final api = FakeApi()..account = consentedUser;
      final h = await pumpAuthApp(tester, prefs: {'rashi': 4}, api: api, store: MemoryTokenStore()..value = savedSession(consentedUser), overrides: [pushServiceProvider.overrideWithValue(FakePush())]);
      await goToMe(tester);
      await tapKey(tester, const ValueKey('sign-out'));
      await tester.tap(find.byKey(const ValueKey('signout-cancel')));
      await tester.pumpAndSettle();
      expect(h.api.log, isNot(contains('logout'))); // cancelled: still signed in
      await tapKey(tester, const ValueKey('sign-out'));
      await tester.tap(find.byKey(const ValueKey('signout-confirm')));
      await tester.pumpAndSettle();
      expect(h.api.loggedOutPushToken, FakePush.token);
    });

    testWidgets('sign out clears everything and Today falls back to the Moon sign', (tester) async {
      final h = await launchSignedIn(tester, consentedUser, withProfile: true);
      expect(find.byKey(const ValueKey('personal-tag')), findsOneWidget);
      await goToMe(tester);
      await tapKey(tester, const ValueKey('sign-out'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('signout-confirm')));
      await tester.pumpAndSettle();
      expect(h.api.log, contains('logout'));
      expect(h.google.signOuts, 1);
      expect(h.store.value, isNull);
      expect(find.byKey(const ValueKey('sign-in')), findsOneWidget); // back on the launch screen
      expect(find.byKey(const ValueKey('personal-tag')), findsNothing);
    });

    testWidgets('delete asks first; cancel keeps the account', (tester) async {
      final h = await launchSignedIn(tester, consentedUser);
      await goToMe(tester);
      await tapKey(tester, const ValueKey('delete-account'));
      expect(find.text('Delete your account?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('delete-cancel')));
      await tester.pumpAndSettle();
      expect(h.api.log, isNot(contains('delete')));
      expect(find.byKey(const ValueKey('account-name'), skipOffstage: false), findsOneWidget); // scrolled above the fold
    });

    testWidgets('confirming delete removes the account and signs out', (tester) async {
      final h = await launchSignedIn(tester, consentedUser, withProfile: true);
      await goToMe(tester);
      await tapKey(tester, const ValueKey('delete-account'));
      await tester.tap(find.byKey(const ValueKey('delete-confirm')));
      await tester.pumpAndSettle();
      expect(h.api.log, contains('delete'));
      expect(h.api.account, isNull);
      expect(h.store.value, isNull);
      expect(find.byKey(const ValueKey('sign-in')), findsOneWidget);
      expect(find.text('Your account was deleted.'), findsOneWidget); // still shown after the screen changed
    });

    testWidgets('a failed delete says so and stays signed in', (tester) async {
      final h = await launchSignedIn(tester, consentedUser);
      h.api.deleteFails = true;
      await goToMe(tester);
      await tapKey(tester, const ValueKey('delete-account'));
      await tester.tap(find.byKey(const ValueKey('delete-confirm')));
      await tester.pumpAndSettle();
      expect(find.text('Could not delete the account. Please try again.'), findsOneWidget);
      expect(find.byKey(const ValueKey('account-name'), skipOffstage: false), findsOneWidget); // scrolled above the fold
      expect(h.store.value, isNotNull);
    });

    testWidgets('the language switch on the launch screen changes the text and sends nothing', (tester) async {
      final out = await pumpAuthApp(tester, prefs: {'rashi': 4});
      expect(find.text('Twelve signs.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('launch-lang-hi')));
      await tester.pumpAndSettle();
      expect(find.text('बारह राशियाँ।'), findsOneWidget);
      expect(find.text('Google से जारी रखें'), findsOneWidget);
      expect(out.api.log, isEmpty);
    });

    testWidgets('signed in: language, city and going back to the default are all saved', (tester) async {
      final h = await launchSignedIn(tester, consentedUser);
      await goToMe(tester);
      await tapKey(tester, const ValueKey('lang-hi'));
      expect(h.api.log.where((l) => l.startsWith('update')), ['update:lang=hi']);
      await tapKey(tester, const ValueKey('me-city'));
      await tester.enterText(find.byKey(const ValueKey('city-search')), 'pun');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('city-${pune.id}')));
      await tester.pumpAndSettle();
      expect(h.api.log.where((l) => l.startsWith('update')).last, 'update:home=1259229');
      await tapKey(tester, const ValueKey('me-city'));
      await tester.tap(find.byKey(const ValueKey('city-skip')));
      await tester.pumpAndSettle();
      expect(h.api.log.where((l) => l.startsWith('update')).last, 'update:home=null');
    });
  });

  group('the other tabs', () {
    testWidgets('Chart: signed in without birth details offers to add them', (tester) async {
      await launchSignedIn(tester, consentedUser);
      await tapKey(tester, const ValueKey('tab-1'));
      expect(find.byKey(const ValueKey('chart-add-birth')), findsOneWidget);
    });

    testWidgets('Chart: with a profile it shows the birth details', (tester) async {
      await launchSignedIn(tester, consentedUser, withProfile: true);
      await tapKey(tester, const ValueKey('tab-1'));
      expect(find.byKey(const ValueKey('chart-birth')), findsOneWidget);
      expect(find.text('15 May 1990 · 10:00 AM · Pune'), findsOneWidget);
      expect(find.text('Lagna · Leo'), findsOneWidget); // the chart itself is drawn
    });

    testWidgets('Ask: signed in shows suggestions; tapping one sends it and the reply and count appear', (tester) async {
      final h = await launchSignedIn(tester, consentedUser);
      await tapKey(tester, const ValueKey('tab-2'));
      expect(find.byKey(const ValueKey('ask-suggestion-3')), findsOneWidget);
      await tapKey(tester, const ValueKey('ask-suggestion-0'));
      await tester.pumpAndSettle();
      expect(h.api.chatSent, ['How is my day today?']);
      expect(find.text('A calm answer to: How is my day today?'), findsOneWidget);
      expect(find.byKey(const ValueKey('ask-left')), findsNothing); // Premium with plenty left is not counted down to
      expect(find.byKey(const ValueKey('ask-suggestion-0')), findsNothing);
    });

    testWidgets('Ask: typing a message sends it; earlier messages are shown when the chat opens', (tester) async {
      final api = FakeApi()
        ..account = consentedUser
        ..chatSaved = const [ChatMessage(role: 'user', text: 'Earlier question'), ChatMessage(role: 'assistant', text: 'Earlier answer')];
      final h = await pumpAuthApp(tester, prefs: {'rashi': 4}, api: api, store: MemoryTokenStore()..value = savedSession(consentedUser));
      await tapKey(tester, const ValueKey('tab-2'));
      expect(find.text('Earlier question'), findsOneWidget);
      expect(find.text('Earlier answer'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('ask-input')), 'Is today good for a talk?');
      await tapKey(tester, const ValueKey('ask-send'));
      await tester.pumpAndSettle();
      expect(h.api.chatSent, ['Is today good for a talk?']);
      expect(find.text('A calm answer to: Is today good for a talk?'), findsOneWidget);
    });

    testWidgets('Ask: the answer appears word by word, with the typing note only before the first words', (tester) async {
      final h = await launchSignedIn(tester, consentedUser);
      await tapKey(tester, const ValueKey('tab-2'));
      h.api.holdChat = Completer<void>();
      await tester.enterText(find.byKey(const ValueKey('ask-input')), 'Hello');
      await tapKey(tester, const ValueKey('ask-send'));
      await tester.pump();
      await tester.pump();
      expect(find.text('A calm'), findsOneWidget); // the first piece is already on screen
      expect(find.byKey(const ValueKey('ask-typing')), findsNothing);
      expect(find.byKey(const ValueKey('ask-clear')), findsNothing); // cannot clear while it is being written
      h.api.holdChat!.complete();
      await tester.pumpAndSettle();
      expect(find.text('A calm answer to: Hello'), findsOneWidget);
    });

    testWidgets('Ask: the disclaimer is shown, and Clear chat deletes the chat after a confirmation', (tester) async {
      final api = FakeApi()
        ..account = consentedUser
        ..chatSaved = const [ChatMessage(role: 'user', text: 'Earlier question'), ChatMessage(role: 'assistant', text: 'Earlier answer')];
      final h = await pumpAuthApp(tester, prefs: {'rashi': 4}, api: api, store: MemoryTokenStore()..value = savedSession(consentedUser));
      await tapKey(tester, const ValueKey('tab-2'));
      expect(find.byKey(const ValueKey('ask-disclaimer')), findsOneWidget);
      await tapKey(tester, const ValueKey('ask-clear'));
      await tapKey(tester, const ValueKey('ask-clear-no'));
      expect(h.api.chatDeletes, 0);
      expect(find.text('Earlier question'), findsOneWidget);
      await tapKey(tester, const ValueKey('ask-clear'));
      await tapKey(tester, const ValueKey('ask-clear-yes'));
      await tester.pumpAndSettle();
      expect(h.api.chatDeletes, 1);
      expect(find.text('Earlier question'), findsNothing);
      expect(find.byKey(const ValueKey('ask-suggestion-0')), findsOneWidget); // empty again
      expect(find.byKey(const ValueKey('ask-clear')), findsNothing);
    });

    testWidgets('Ask: a failed send says why, keeps the text in the box, and can be sent again', (tester) async {
      final h = await launchSignedIn(tester, consentedUser);
      await tapKey(tester, const ValueKey('tab-2'));
      h.api.chatSendStatus = 503;
      await tester.enterText(find.byKey(const ValueKey('ask-input')), 'Hello guide');
      await tapKey(tester, const ValueKey('ask-send'));
      await tester.pumpAndSettle();
      expect(find.textContaining('not available right now'), findsOneWidget);
      expect(find.text('Hello guide'), findsOneWidget); // back in the box
      h.api.chatSendStatus = 429;
      await tapKey(tester, const ValueKey('ask-send'));
      await tester.pumpAndSettle();
      expect(find.text('Give me a moment and try again'), findsOneWidget);
      expect(find.byKey(const ValueKey('ask-input')), findsOneWidget);
      expect(find.text('Hello guide'), findsOneWidget);
      h.api.chatSendStatus = null;
      await tapKey(tester, const ValueKey('ask-send'));
      await tester.pumpAndSettle();
      expect(find.text('A calm answer to: Hello guide'), findsOneWidget);
      expect(find.byKey(const ValueKey('ask-problem')), findsNothing);
    });

    testWidgets('Ask: a chat that fails to load can be retried', (tester) async {
      final h = await launchSignedIn(tester, consentedUser);
      h.api.chatLoadFails = true;
      await tapKey(tester, const ValueKey('tab-2'));
      expect(find.byKey(const ValueKey('ask-load-failed')), findsOneWidget);
      h.api.chatLoadFails = false;
      await tapKey(tester, const ValueKey('ask-retry'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ask-suggestion-0')), findsOneWidget);
    });
  });
}
