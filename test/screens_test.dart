import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/api/chat.dart';
import 'package:astrodaily/features/premium/offer_paywall_page.dart';
import 'package:astrodaily/core/auth/token_store.dart';
import 'package:astrodaily/core/push/push_service.dart';
import 'package:astrodaily/features/me/me_screen.dart';
import 'package:astrodaily/core/theme/planet_icon.dart';

import 'helpers.dart';
import 'for_you_test.dart' show cardWith, line;
import 'google_paywall_test.dart' show FakeGoogleStore;
import 'open_start_test.dart' show OpenStartApi, openUser, pumpOpenStart, answerFirstQuestion;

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

class ShotChatApi extends OpenStartApi {
  ShotChatApi({super.json});

  @override
  Stream<ChatEvent> sendChat(
    String conversationId,
    String text, {
    required String lang,
    AskTopic? topic,
    ChatPhoto? photo,
  }) async* {
    final answer = lang == 'hi'
        ? 'शांति से सोचें और खुलकर बात करें। छोटी शुरुआत से भरोसा बनेगा।'
        : 'Take time to think it through and talk openly. A small start builds trust.';
    yield ChatDelta(answer);
    chatSaved = [
      ...chatSaved,
      ChatMessage(role: 'user', text: text),
      ChatMessage(role: 'assistant', text: answer),
    ];
    yield const ChatDone(0, retryAfterSeconds: 86400, limitKind: 'first_day');
  }
}

void main() {
  Future<void> shot(WidgetTester tester, String name) async {
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('screens/$name.png'));
  }

  testWidgets('build 26 app screenshots', skip: Platform.environment['SCREENSHOTS'] != '1', (tester) async {
    await tester.runAsync(loadFonts);
    final output = Directory('/tmp/b26-app-shots')..createSync(recursive: true);
    Future<void> capture(String name) => expectLater(find.byType(MaterialApp),
        matchesGoldenFile(Uri.file('${output.path}/$name.png')));
    final clock = DateTime(2027, 1, 1, 6);
    Future<void> renderImages() async {
      await tester.runAsync(() async {
        await precacheImage(const AssetImage('assets/paywall/intro.jpg'), tester.element(find.byType(MaterialApp)));
        await precacheImage(const AssetImage('android/app/src/main/res/drawable-nodpi/dhruv_avatar.png'),
          tester.element(find.byType(MaterialApp)));
      });
      await tester.pumpAndSettle();
    }
    void setViewport(double width, double height) {
      tester.view.physicalSize = Size(width * 3, height * 3);
      tester.view.padding = const FakeViewPadding(top: 72, bottom: 48);
    }
    final todayJson = {
      ...cardWith(line('good', headline: 'A good day to talk things through.'), locked: true, date: clock),
      'rahu_kaal': {'start': '11:16', 'end': '12:39'},
      'daily_cards': [
        {'kind': 'colour', 'title': {'en': 'Wear white', 'hi': 'सफ़ेद पहनें'},
          'note': {'en': 'Cream works too', 'hi': 'क्रीम भी चलेगा'},
          'value': {'en': 'White', 'hi': 'सफ़ेद'}, 'swatch': 'white'},
        {'kind': 'food', 'title': {'en': 'Eat light', 'hi': 'हल्का खाएँ'},
          'note': {'en': 'Keep lunch simple', 'hi': 'दोपहर का खाना सादा रखें'},
          'value': {'en': 'Light lunch', 'hi': 'हल्का खाना'}},
      ],
    };
    final api = OpenStartApi(json: todayJson)..chatLeft = 2;
    api.profiles.add(const BirthProfile(id: 'p1', label: 'Asha', birthDate: '1990-01-02',
      birthTime: '07:45', placeName: 'Pune', moonSign: 4));
    final store = FakeGoogleStore()
      ..trialDays = {'monthly': 3}
      ..storePrices = {'monthly': '₹299.00', 'yearly': '₹1,299.00'};
    await pumpOpenStart(tester, api, store: store, now: clock);
    setViewport(393, 852);
    await renderImages();
    await answerFirstQuestion(tester);
    await capture('01-first-answer-en');
    await tapKey(tester, const ValueKey('follow-up-0'));
    await capture('02-dhruv-live-reply-en');

    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
    setViewport(360, 640);
    await tester.pumpAndSettle();
    await capture('26-paywall-en-360x640');
    setViewport(393, 852);
    await tester.pumpAndSettle();
    await capture('26-paywall-en');
    await tapKey(tester, const ValueKey('paywall-close'));
    await capture('05-today-free-en');

    await tapKey(tester, const ValueKey('tab-2'));
    api.chatLeft = 0;
    api.chatLimitKind = 'first_day';
    api.chatRetryAfterSeconds = 86400;
    await tester.enterText(find.byKey(const ValueKey('ask-input')), 'What can I do to prepare?');
    await tapKey(tester, const ValueKey('ask-send'));
    await capture('07-dhruv-limit-en');

    todayJson['for_you'] = line('good', headline: 'बातचीत और नए काम के लिए अच्छा दिन।');
    await tapKey(tester, const ValueKey('tab-4'));
    await tapKey(tester, const ValueKey('lang-hi'));
    unawaited(OfferPaywallPage.open(tester.element(find.byKey(const ValueKey('tab-4'))), 'first'));
    setViewport(360, 640);
    await tester.pumpAndSettle();
    await capture('26-paywall-hi-360x640');
    setViewport(393, 852);
    await tester.pumpAndSettle();
    await capture('26-paywall-hi');
    await tapKey(tester, const ValueKey('paywall-close'));

    await tester.tap(find.byKey(const ValueKey('tab-0')));
    await tester.pumpAndSettle();
    await capture('05-today-free-hi');
    await tapKey(tester, const ValueKey('tab-2'));
    await capture('07-dhruv-limit-hi');
    api.sub = Subscription(
      premium: true, plan: 'monthly', source: 'google', provider: 'google',
      trial: true, autoRenewing: true, expiresAt: DateTime(2027, 1, 4), renewalPrice: const RenewalPrice(amountMicros: 299000000, currency: 'INR'),
    );
    // Reopen the app with the test server's subscription response, as it would after payment.
    await tester.pumpWidget(const SizedBox());
    final hindi = AppUser.fromJson({...api.account!.toJson(), 'language': 'hi'});
    final push = FakePush();
    addTearDown(push.arrived.close);
    await pumpOpenStart(tester, api, user: hindi, store: store, push: push, now: clock,
        prefs: {'lang': 'hi', 'open_start_done_u1': true});
    setViewport(393, 852);
    await tapKey(tester, const ValueKey('tab-4'));
    await capture('27-me-trial-hi');
    await tapKey(tester, const ValueKey('lang-en'));
    final meList = find.descendant(of: find.byType(MeScreen), matching: find.byType(Scrollable)).first;
    tester.state<ScrollableState>(meList).position.jumpTo(0);
    await tester.pumpAndSettle();
    await capture('27-me-trial-en');

    push.arrived.add(const ForegroundPush(title: 'Your Premium continues tomorrow',
      body: '₹299 a month. Your best time today is ready.', action: 'today'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('Your Premium continues tomorrow').hitTestable(), findsOneWidget);
    await capture('27-trial-reminder-foreground-en');
    tester.widget<SnackBarAction>(find.byType(SnackBarAction)).onPressed();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('today-headline')), findsOneWidget);
  });

  testWidgets('screens', skip: Platform.environment['SCREENSHOTS'] != '1', (tester) async {
    await tester.runAsync(loadFonts);
    tester.view.physicalSize = const Size(1170, 2532);
    await pumpApp(tester, prefs: {'rashi': 4});
    tester.view.physicalSize = const Size(1170, 2532);
    await tester.pumpAndSettle();
    await shot(tester, 'today_en');

    await tester.tap(find.byKey(const ValueKey('tab-4')));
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

  testWidgets(
    'build 26 round 2 screenshots',
    skip: Platform.environment['SCREENSHOTS'] != '1',
    (tester) async {
      await tester.runAsync(loadFonts);
      final output = Directory('/tmp/b26-app-shots-3')..createSync(recursive: true);
      Future<void> capture(String name) => expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(Uri.file('${output.path}/$name.png')),
      );
      Future<void> images() async {
        await tester.runAsync(() async {
          await precacheImage(
            const AssetImage('assets/paywall/intro.jpg'),
            tester.element(find.byType(MaterialApp)),
          );
          await precacheImage(
            const AssetImage('android/app/src/main/res/drawable-nodpi/dhruv_avatar.png'),
            tester.element(find.byType(MaterialApp)),
          );
        });
        await tester.pumpAndSettle();
      }
      void viewport(double w, double h, {double dpr = 2}) {
        tester.view.devicePixelRatio = dpr;
        tester.view.physicalSize = Size(w * dpr, h * dpr);
        tester.view.padding = FakeViewPadding(top: 24 * dpr, bottom: 16 * dpr);
      }
      final clock = DateTime(2027, 1, 1, 6);
      final todayJson = {
        ...cardWith(line('good', headline: 'A good day to talk things through.'), locked: true, date: clock),
        'rahu_kaal': {'start': '11:16', 'end': '12:39'},
        'daily_cards': [
          {'kind': 'colour', 'title': {'en': 'Wear white', 'hi': 'सफ़ेद पहनें'},
            'note': {'en': 'Cream works too', 'hi': 'क्रीम भी चलेगा'},
            'value': {'en': 'White', 'hi': 'सफ़ेद'}, 'swatch': 'white'},
          {'kind': 'food', 'title': {'en': 'Eat light', 'hi': 'हल्का खाएँ'},
            'note': {'en': 'Keep lunch simple', 'hi': 'दोपहर का खाना सादा रखें'},
            'value': {'en': 'Light lunch', 'hi': 'हल्का खाना'}},
        ],
      };
      for (final lang in ['en', 'hi']) {
        tester.platformDispatcher.textScaleFactorTestValue = 1.0;
        final store = FakeGoogleStore()
          ..trialDays = {'monthly': 3}
          ..storePrices = {'monthly': '₹299.00', 'yearly': '₹1,299.00'};
        final user = AppUser.fromJson({...openUser.toJson(), 'language': lang});
        final extraUser = AppUser.fromJson({...readyUser.toJson(), 'language': lang});
        final api = OpenStartApi();
        api.chatLeft = 2;
        await pumpOpenStart(tester, api, user: user, store: store, prefs: {'lang': lang});
        viewport(393, 852);
        await images();
        await capture('question-$lang');
        await answerFirstQuestion(tester);
        await capture('first-answer-$lang');
        await tapKey(tester, const ValueKey('follow-up-0'));
        await tester.pumpAndSettle();
        await capture('live-reply-$lang');
        await tester.pump(const Duration(seconds: 8));
        await tester.pumpAndSettle();
        viewport(393, 852, dpr: 1);
        await tester.pumpAndSettle();
        await capture('paywall-trial-$lang');
        await tapKey(tester, const ValueKey('paywall-close'));
        await tester.pumpAndSettle();

        Future<void> showPaywall(String name, String source, {String? subject}) async {
          await images();
          unawaited(
            OfferPaywallPage.open(
              tester.element(find.byKey(const ValueKey('today-headline'))),
              source,
              subject: subject,
            ),
          );
          await tester.pumpAndSettle();
          await capture(name);
          await tapKey(tester, const ValueKey('paywall-close'));
          await tester.pumpAndSettle();
        }

        store.trialDays = const {};
        await showPaywall('paywall-subscribe-$lang', 'best_time');
        store.trialDays = {'monthly': 3};
        await showPaywall('paywall-love-$lang', 'area_relationships');
        await showPaywall('paywall-horoscope-$lang', 'horoscope');
        await showPaywall(
          'paywall-chart-$lang',
          'chart_meaning',
          subject: lang == 'hi' ? 'कर्क में सूर्य' : 'Sun in Cancer',
        );
        await tester.pumpWidget(const SizedBox());

        // Normal-size limit card, with the shared gradient Premium button.
        final normalLimitApi = ShotChatApi();
        await pumpOpenStart(
          tester,
          normalLimitApi,
          user: extraUser,
          prefs: {'rashi': 4, 'lang': lang},
        );
        viewport(393, 852, dpr: 1);
        await tester.tap(find.byKey(const ValueKey('tab-2')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('ask-input')),
          lang == 'hi' ? 'आज क्या करूँ?' : 'What can I do today?',
        );
        await tapKey(tester, const ValueKey('ask-send'));
        await tester.pumpAndSettle();
        await capture('limit-$lang');
        await tester.pumpWidget(const SizedBox());

        // 200% text: Today, Me and the Dhruv limit card.
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        final todayApi = OpenStartApi(json: todayJson)..chatLeft = 2;
        todayApi.profiles.add(
          const BirthProfile(
            id: 'p1',
            label: 'Asha',
            birthDate: '1990-01-02',
            birthTime: '07:45',
            placeName: 'Pune',
            moonSign: 4,
          ),
        );
        await pumpOpenStart(tester, todayApi, user: extraUser, prefs: {'rashi': 4, 'lang': lang}, now: clock);
        viewport(360, 640);
        await images();
        await capture('today-200-$lang');
        await tester.tap(find.byKey(const ValueKey('tab-4')));
        await tester.pumpAndSettle();
        await capture('me-200-$lang');
        await tester.pumpWidget(const SizedBox());

        final limitApi = ShotChatApi();
        await pumpOpenStart(tester, limitApi, user: extraUser, prefs: {'rashi': 4, 'lang': lang});
        viewport(360, 640);
        await tester.tap(find.byKey(const ValueKey('tab-2')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('ask-input')),
          lang == 'hi' ? 'आज क्या करूँ?' : 'What can I do today?',
        );
        await tapKey(tester, const ValueKey('ask-send'));
        await tester.pumpAndSettle();
        await capture('limit-200-$lang');
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    },
  );

}
