import 'dart:async';

import 'package:astrodaily/core/api/api_client.dart';
import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/api/chat.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/auth/token_store.dart';
import 'package:astrodaily/core/i18n/open_start_strings.dart';
import 'package:astrodaily/core/i18n/strings.dart';
import 'package:astrodaily/core/state/auth.dart';
import 'package:astrodaily/core/state/billing.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:astrodaily/features/premium/offer_paywall_page.dart';
import 'package:astrodaily/features/me/me_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'google_paywall_test.dart' show FakeGoogleStore;
import 'helpers.dart';

const openUser = AppUser(
  id: 'u1',
  email: 'test@example.com',
  firstName: 'Asha',
  lastName: 'Verma',
  dateOfBirth: '1990-01-02',
  onboarded: true,
  consentVersion: consentVersion,
  openStart: true,
  earlyPaywall: true,
);

const shop = Plans(
  provider: 'google',
  plans: [
    Plan(id: 'monthly', periodDays: 30, priceInr: 199, trialDays: 7),
    Plan(id: 'yearly', periodDays: 365, priceInr: 999, trialDays: 7),
  ],
);

Finder _key(String key) => find.byKey(ValueKey(key));

class OpenStartApi extends FakeApi {
  OpenStartApi({super.json}) {
    plansResult = shop;
    sub = const Subscription(premium: false, provider: 'google');
  }

  @override
  Future<void> paywallSeen() async {
    await super.paywallSeen();
    final user = account;
    if (user != null) {
      account = AppUser.fromJson({...user.toJson(), 'early_paywall': false});
    }
  }

  @override
  Future<Subscription> buy(
    String? productId,
    String purchaseToken, {
    RenewalPrice? shownPrice,
  }) async {
    await super.buy(productId, purchaseToken);
    return sub = Subscription(
      premium: true,
      plan: productId,
      source: 'google',
      provider: 'google',
      trial: storeTrial,
      autoRenewing: true,
      expiresAt: DateTime(2027, 1, 4),
    );
  }
}

class CheckoutStore extends FakeGoogleStore {
  bool cancel = false;
  bool fail = false;
  Future<void> Function()? beforeAlreadyOwned;

  @override
  Future<String?> purchase(
    Plan plan, {
    required bool trial,
    required Future<bool> Function() confirm,
  }) async {
    await beforeAlreadyOwned?.call();
    if (beforeAlreadyOwned != null) {
      throw ApiException('already owned', status: 409);
    }
    if (cancel) return null;
    if (fail) throw StateError('failed to start checkout');
    return super.purchase(plan, trial: trial, confirm: confirm);
  }
}

Future<void> pumpOpenStart(
  WidgetTester tester,
  OpenStartApi api, {
  AppUser user = openUser,
  FakeGoogleStore? store,
  FakePush? push,
  Map<String, Object> prefs = const {},
  DateTime? now,
}) async {
  api.account = user;
  await pumpAuthApp(
    tester,
    api: api,
    store: MemoryTokenStore()..value = savedSession(user),
    overrides: [
      storeProvider('google').overrideWithValue(store ?? FakeGoogleStore()),
      if (push != null) pushServiceProvider.overrideWithValue(push),
    ],
    prefs: {'rashi': 4, ...prefs},
    now: now,
  );
}

Future<void> answerFirstQuestion(WidgetTester tester) async {
  await tapKey(tester, const ValueKey('choice-job'));
  await tester.tap(_key('get-answer'));
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'question, one real streamed answer, then the paywall opens once',
    (tester) async {
      final api = OpenStartApi()..holdChat = Completer<void>();
      await pumpOpenStart(tester, api);
      await answerFirstQuestion(tester);
      expect(_key('follow-up-0'), findsOneWidget);
      expect(_key('follow-up-1'), findsOneWidget);
      await tapKey(tester, const ValueKey('follow-up-0'));
      expect(api.chatSent, ['What should I check before I say yes?']);
      expect(api.chatRequests.single.topic?.label, 'Should I take this job?');
      expect(api.chatRequests.single.topic?.note, contains('First message.'));
      await tester.pump(const Duration(seconds: 8));
      expect(_key('paywall-title'), findsNothing);
      api.holdChat!.complete();
      await tester.pumpAndSettle();
      expect(find.textContaining('A calm answer to:'), findsOneWidget);
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();
      expect(find.text('Ask Dhruv every day'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_key('today-headline'), findsOneWidget);
      expect(api.paywallViews, 1);
      expect(
        analyticsLog.events,
        containsAllInOrder([
          'paywall_view {source: first}',
          'paywall_closed {source: first}',
        ]),
      );

      await tester.pumpWidget(const SizedBox());
      await pumpOpenStart(tester, api, user: api.account!);
      expect(_key('today-headline'), findsOneWidget);
      expect(api.paywallViews, 1);
    },
  );

  testWidgets('the early offer waits while the live reply is being typed over', (
    tester,
  ) async {
    final api = OpenStartApi();
    await pumpOpenStart(tester, api);
    await answerFirstQuestion(tester);
    await tapKey(tester, const ValueKey('follow-up-0'));
    await tester.pumpAndSettle();
    await tester.tap(_key('ask-input'));
    await tester.enterText(_key('ask-input'), 'my own follow-up');
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
    expect(_key('paywall-title'), findsNothing);

    await tester.enterText(_key('ask-input'), '');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
    expect(_key('paywall-title'), findsOneWidget);
  });

  testWidgets('the early offer waits while the reply is scrolled away and restarts', (
    tester,
  ) async {
    final api = OpenStartApi();
    api.chatSaved = [
      for (var i = 0; i < 6; i++) ...[
        const ChatMessage(role: 'user', text: 'Earlier question'),
        const ChatMessage(role: 'assistant', text: 'Earlier answer from Dhruv.'),
      ],
    ];
    await pumpOpenStart(tester, api);
    await answerFirstQuestion(tester);
    await tapKey(tester, const ValueKey('follow-up-0'));
    await tester.pumpAndSettle();
    final reply = find.textContaining('A calm answer to:');
    expect(reply, findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.dragFrom(const Offset(200, 300), const Offset(0, 600));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
    expect(_key('paywall-title'), findsNothing);

    await tester.dragFrom(const Offset(200, 300), const Offset(0, -900));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
    expect(_key('paywall-title'), findsOneWidget);
  });

  testWidgets('a finish call with no matching account does not leave the flow stuck', (
    tester,
  ) async {
    final api = OpenStartApi();
    await pumpOpenStart(tester, api);
    await answerFirstQuestion(tester);
    final container = ProviderScope.containerOf(
      tester.element(_key('open-app')),
    );
    container.read(authProvider.notifier).sessionEnded();
    await tester.tap(_key('open-app'));
    // The account is back (same id) before the next frame: the flow must still be able to finish.
    api.loginResult = openUser;
    await container.read(authProvider.notifier).signIn();
    await tester.pumpAndSettle();
    await tester.tap(_key('open-app'));
    await tester.pumpAndSettle();
    expect(_key('paywall-title'), findsOneWidget);
    await tapKey(tester, const ValueKey('paywall-close'));
    expect(_key('today-headline'), findsOneWidget);
  });

  testWidgets('skipping the follow-up also shows the early paywall only once', (
    tester,
  ) async {
    final api = OpenStartApi();
    await pumpOpenStart(tester, api);
    await answerFirstQuestion(tester);
    await tapKey(tester, const ValueKey('open-app'));
    expect(analyticsLog.events, contains('paywall_view {source: first_skip}'));
    await tapKey(tester, const ValueKey('paywall-close'));
    expect(_key('today-headline'), findsOneWidget);
    expect(api.chatSent, isEmpty);
    expect(api.paywallViews, 1);
  });

  testWidgets(
    'with the early offer off a new open account still gets its answer',
    (tester) async {
      final api = OpenStartApi();
      final user = AppUser.fromJson({
        ...openUser.toJson(),
        'early_paywall': false,
      });
      await pumpOpenStart(tester, api, user: user);
      await answerFirstQuestion(tester);
      await tapKey(tester, const ValueKey('open-app'));
      expect(_key('today-headline'), findsOneWidget);
      expect(api.paywallViews, 0);
    },
  );

  testWidgets(
    'a server that omits the flags goes straight to the regular free app',
    (tester) async {
      final api = OpenStartApi();
      final json = readyUser.toJson()
        ..remove('open_start')
        ..remove('early_paywall');
      await pumpOpenStart(tester, api, user: AppUser.fromJson(json));
      expect(_key('today-headline'), findsOneWidget);
      expect(api.log, isNot(contains('decision')));
      expect(api.paywallViews, 0);
    },
  );

  test('every tap source uses its localized title and subtitle', () {
    const groups = {
      'Ask Dhruv every day': ['first', 'first_skip', 'push', 'offer_push'],
      'Ask Dhruv more today': ['ask_limit'],
      'See your best time today': ['best_time'],
      'See that day’s forecast': ['day', 'calendar_day', 'today_day', 'week_day'],
      'See your next seven days': ['week'],
      'Find a good time': ['muhurta'],
      'See every day’s good score': ['calendar'],
      'Check if a date suits your plan': ['date_check'],
      'Check this date for your activity': ['date_check_task'],
      'See the full date check': ['date_check_full'],
      'Read today’s full horoscope': ['horoscope'],
      'Read tomorrow’s full horoscope': ['horoscope_tomorrow'],
      'See all 5 planets today': ['planet_story'],
      'Talk it out today, or give it time?': ['area_relationships'],
      'Do more today, or rest?': ['area_health'],
      'Learn something new, or slow down?': ['area_mind'],
      'See all five area readings': ['area'],
      'See today’s career reading': ['area_career'],
      'See today’s money reading': ['area_money'],
      'Read what your chart means': ['chart_meaning'],
      'Read your full birth chart': ['chart_premium'],
      'See this person’s full chart': ['chart_profile'],
      'See every chart style': ['chart_scheme'],
      'See your navamsa chart': ['chart_navamsa'],
      'See your saptamsa chart': ['chart_saptamsa'],
      'See your dashamsa chart': ['chart_dashamsa'],
      'Read every planet’s placement': ['chart_readings'],
      'Read all your yogas': ['yogas'],
      'Understand your dasha': ['dasha'],
      'Listen to Dhruv’s replies': ['ask_voice'],
      'Play every calming sound': ['sound_track'],
      'See the sky on any date': ['solar'],
    };
    for (final group in groups.entries) {
      for (final source in group.value) {
        final english = const Strings('en').offerHeadline(source);
        final hindi = const Strings('hi').offerHeadline(source);
        expect(english.$1, group.key, reason: source);
        // The question-limit screen has no second line: Premium has no daily limit to name.
        expect(english.$2, source == 'ask_limit' ? isEmpty : isNotEmpty, reason: source);
        expect(english.$1.toLowerCase(), isNot(contains('auspicious')), reason: source);
        expect(english.$2.toLowerCase(), isNot(contains('auspicious')), reason: source);
        expect(hindi.$1, matches(RegExp(r'[\u0900-\u097f]')), reason: source);
        if (source != 'ask_limit') expect(hindi.$2, matches(RegExp(r'[\u0900-\u097f]')), reason: source);
      }
    }
  });

  test('day titles use the tapped weekday and chart titles use the placement', () {
    const en = Strings('en'), hi = Strings('hi');
    expect(
      en.offerHeadline('today_day', date: DateTime(2027, 1, 3)).$1,
      'Sunday’s forecast',
    );
    expect(
      hi.offerHeadline('calendar_day', date: DateTime(2027, 1, 4)).$1,
      'सोमवार का राशिफल देखें',
    );
    expect(
      en.offerHeadline('chart_meaning', subject: 'Sun in Cancer').$1,
      'What Sun in Cancer means for you',
    );
    expect(
      hi.offerHeadline('chart_meaning', subject: 'कर्क में सूर्य').$1,
      'कर्क में सूर्य का आपके लिए क्या मतलब है?',
    );
    expect(en.offerHeadline('dasha', subject: 'Saturn').$1, 'Understand your Saturn dasha');
    expect(hi.offerHeadline('dasha', subject: 'शनि').$1, 'अपनी शनि दशा को समझें');
    expect(en.offerHeadline('chart_profile', subject: 'Asha').$1, 'See Asha’s full chart');
    expect(hi.offerHeadline('chart_profile', subject: 'आशा').$1, 'आशा की पूरी कुंडली देखें');
  });

  test('Hindi copy uses the everyday wording from the review', () {
    const hi = Strings('hi');
    expect(hi.decSub, 'जो बात आपसे सबसे ज़्यादा जुड़ती हो, उसे चुनें।');
    expect(hi.decLoveLine, 'रिश्ते, शादी और नए साथी');
    expect(hi.decFamilyLine, 'माता-पिता, बच्चे और घर');
    expect(hi.decGetAnswer, 'जवाब देखें');
    expect(
      hi.askDisclaimer,
      'यह सिर्फ़ सोच-विचार के लिए है। इसे इलाज, कानून या पैसों की सलाह न समझें।',
    );
    expect(hi.askLeft(2), 'आज 2 मुफ़्त सवाल और पूछ सकते हैं।');
    expect(hi.askLeft(5, free: false), 'आज 5 सवाल और पूछ सकते हैं।');
    expect(hi.startFreeDays(3), '3 दिन मुफ़्त शुरू करें');
    expect(
      hi.offerHeadline('first').$2,
      'आपकी कुंडली, शुभ समय और शुभ तारीखें।',
    );
    expect(hi.seeBestTimeWithPremium, 'प्रीमियम में शुभ समय देखें');
    expect(hi.headline(4), 'आज पहल करने का अच्छा दिन है।');
    expect(hi.sounds, 'ध्वनि');
    expect(hi.me, 'प्रोफ़ाइल');
    expect(hi.offerHeadline('chart_scheme').$1, 'कुंडली के सभी रूप देखें');
    expect(hi.limitFirstDay, 'आज के 3 मुफ़्त सवाल पूरे हुए।');
    expect(hi.nextFreeQuestionTomorrow, 'कल फिर मुफ़्त सवाल पूछ सकते हैं।');
    expect(hi.offerHeadline('ask_limit').$2, isEmpty); // Premium has no daily limit
  });

  test('terms use every month or every year in both languages', () {
    expect(
      const Strings('en').monthlyOfferTerms('₹299', days: 3),
      '3 days free, then ₹299 every month. Cancel anytime in Google Play.',
    );
    expect(
      const Strings('en').monthlyOfferTerms('₹299'),
      '₹299 every month. Cancel anytime in Google Play.',
    );
    expect(
      const Strings('en').monthlyOfferTerms('₹1,299', yearly: true),
      '₹1,299 every year. Cancel anytime in Google Play.',
    );
    expect(
      const Strings('hi').monthlyOfferTerms('₹299', days: 3),
      '3 दिन मुफ़्त, फिर हर महीने ₹299। Google Play में कभी भी रद्द करें।',
    );
    expect(
      const Strings('hi').monthlyOfferTerms('₹1,299', yearly: true),
      'हर साल ₹1,299। Google Play में कभी भी रद्द करें।',
    );
  });

  for (final days in <int?>[5, null]) {
    testWidgets('monthly offer with Play trial duration $days', (tester) async {
      final api = OpenStartApi();
      final store = CheckoutStore()
        ..storePrices = const {'monthly': '12,49 €', 'yearly': '42,99 €'}
        ..trialDays = {'monthly': ?days};
      await pumpOpenStart(tester, api, user: readyUser, store: store);
      final root = tester.element(_key('today-headline'));
      unawaited(OfferPaywallPage.open(root, 'best_time'));
      tester.view.physicalSize = const Size(1080, 1920);
      await tester.pumpAndSettle();
      expect(_key('plan-yearly'), findsNothing);
      expect(
        find.text(days == null ? 'Subscribe' : 'Start $days free days'),
        findsOneWidget,
      );
      expect(
        find.text(
          '${days == null ? '' : '$days days free, then '}12,49 € every month.',
        ),
        findsOneWidget,
      );
      expect(find.text('Cancel anytime in Google Play.'), findsOneWidget);
      expect(
        find.text(
          '${days == null ? '' : '$days days free, then '}12,49 € every month. Cancel anytime in Google Play.',
        ),
        findsNothing,
      );
      store.cancel = true;
      await tapKey(tester, const ValueKey('buy'));
      expect(_key('paywall-title'), findsOneWidget);
      expect(api.bought, isEmpty);
      store.cancel = false;
      store.fail = true;
      await tapKey(tester, const ValueKey('buy'));
      expect(_key('purchase-failed'), findsOneWidget);
      store.fail = false;
      api.storeTrial = days != null;
      await tapKey(tester, const ValueKey('buy'));
      expect(store.boughtTrial, days != null);
      expect(api.bought.single, 'play-token-for-monthly');
      expect(_key('paywall-title'), findsNothing);
      expect(
        analyticsLog.events,
        containsAllInOrder([
          'paywall_button {source: best_time}',
          'play_sheet {source: best_time, result: cancelled}',
          'play_sheet {source: best_time, result: failed}',
          'play_sheet {source: best_time, result: started}',
        ]),
      );
      await tapKey(tester, const ValueKey('tab-4'));
      if (days != null) {
        expect(find.text('12,49 € a month from 4 Jan 2027'), findsOneWidget);
        expect(
          analyticsLog.events.where(
            (event) => event.startsWith('trial_start '),
          ),
          hasLength(1),
        );
      }
      expect(_key('manage-subscription'), findsOneWidget);
    });
  }

  testWidgets(
    'Hindi checkout and the close button work at 360×640 and 200% text',
    (tester) async {
      final api = OpenStartApi();
      final user = AppUser.fromJson({...readyUser.toJson(), 'language': 'hi'});
      await pumpOpenStart(
        tester,
        api,
        user: user,
        store: FakeGoogleStore(),
        prefs: {'lang': 'hi'},
      );
      tester.view.physicalSize = const Size(1080, 1920);
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      unawaited(
        OfferPaywallPage.open(tester.element(_key('tab-0')), 'best_time'),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(_key('buy'));
      await tester.pumpAndSettle();
      expect(_key('buy').hitTestable(), findsOneWidget);
      expect(_key('paywall-close').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tapKey(tester, const ValueKey('paywall-close'));
      expect(_key('paywall-title'), findsNothing);
      await tapKey(tester, const ValueKey('tab-4'));
      final settingsList = find
          .descendant(
            of: find.byType(MeScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        _key('me-city'),
        100,
        scrollable: settingsList,
      );
      await tester.ensureVisible(_key('me-city'));
      await tester.pumpAndSettle();
      expect(_key('me-city').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final (kind, title) in [
    ('first_day', '3 free questions used today'),
    ('daily', 'Today’s free question is used'),
  ]) {
    testWidgets(
      'shows $kind after the reply and counts the exhausted allowance once',
      (tester) async {
        final api = OpenStartApi()
          ..chatLeft = 0
          ..chatLimitKind = kind
          ..chatRetryAfterSeconds = 3600;
        api.chatSaved = [
          for (var i = 0; i < 5; i++) ...[
            const ChatMessage(role: 'user', text: 'What about tomorrow?'),
            const ChatMessage(
              role: 'assistant',
              text: 'Take time to think through your next step.',
            ),
          ],
        ];
        await pumpOpenStart(tester, api, user: readyUser);
        if (kind == 'first_day') {
          tester.view.physicalSize = const Size(1080, 1920);
          tester.platformDispatcher.textScaleFactorTestValue = 2.0;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        }
        await tapKey(tester, const ValueKey('tab-2'));
        await tester.enterText(_key('ask-input'), 'What can I do today?');
        await tapKey(tester, const ValueKey('ask-send'));
        expect(find.text(title).hitTestable(), findsOneWidget);
        final reply = find.text('A calm answer to: What can I do today?');
        expect(
          tester.getBottomLeft(reply).dy,
          lessThan(tester.getTopLeft(_key('dhruv-premium-card')).dy),
        );
        expect(
          analyticsLog.events.where(
            (event) => event.startsWith('limit_reached '),
          ),
          ['limit_reached {source: app, kind: $kind}'],
        );
      },
    );
  }

  testWidgets('already owned unlocks without starting another trial', (
    tester,
  ) async {
    final api = OpenStartApi();
    final store = CheckoutStore()..trialDays = {'monthly': 3};
    store.beforeAlreadyOwned = () async {
      api.sub = const Subscription(
        premium: true,
        provider: 'google',
        source: 'google',
        trial: true,
      );
    };
    await pumpOpenStart(tester, api, user: readyUser, store: store);
    unawaited(
      OfferPaywallPage.open(
        tester.element(_key('today-headline')),
        'best_time',
      ),
    );
    await tester.pumpAndSettle();
    await tapKey(tester, const ValueKey('buy'));
    expect(_key('paywall-title'), findsNothing);
    expect(api.bought, isEmpty);
    expect(
      analyticsLog.events.where((event) => event.startsWith('trial_start ')),
      isEmpty,
    );
  });
}
