import 'dart:async';

import 'package:astrodaily/core/analytics/analytics.dart';
import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/api/decision.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/auth/token_store.dart';
import 'package:astrodaily/core/notifications/quick_ask.dart';
import 'package:astrodaily/core/state/auth.dart';
import 'package:astrodaily/core/state/billing.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:astrodaily/features/auth/launch_screen.dart';
import 'package:astrodaily/features/calendar/date_check_page.dart' show DateSheet;
import 'package:astrodaily/features/decision/decision_flow.dart';
import 'package:astrodaily/features/shell/root.dart';
import 'package:astrodaily/features/shell/shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'google_paywall_test.dart' show FakeGoogleStore;
import 'helpers.dart';

/// Google Play with a payment sheet the person closes.
class _ClosedSheet extends FakeGoogleStore {
  @override
  Future<String?> purchase(Plan plan, {required bool trial, required Future<bool> Function() confirm}) async => null;
}

class _BrokenSheet extends FakeGoogleStore {
  @override
  Future<String?> purchase(Plan plan, {required bool trial, required Future<bool> Function() confirm}) async => throw StateError('store');
}

/// The server's first answer about the account comes late, and describes it as it was when asked.
class _SlowMe extends FakeApi {
  _SlowMe(this.wait);
  final Future<void> Function() wait;
  @override
  Future<AppUser> me() async {
    final then = account!;
    await wait();
    return then;
  }
}

const _plans = Plans(provider: 'google', plans: [
  Plan(id: 'monthly', periodDays: 30, priceInr: 49, trialDays: 7),
  Plan(id: 'yearly', periodDays: 365, priceInr: 399, trialDays: 7),
]);

void main() {
  Finder k(String key) => find.byKey(ValueKey(key));
  AppUser user({bool locked = true, String lang = 'en'}) => AppUser.fromJson({...readyUser.toJson(), 'language': lang, 'hard_paywall': true, 'locked': locked});

  Future<FakeApi> open(
    WidgetTester tester, {
    bool locked = true,
    String? answered,
    FakeGoogleStore? store,
    FakePush? push,
    FakeWidgetBridge? bridge,
    String lang = 'en',
    void Function(FakeApi)? setup,
    List<Override> more = const [],
  }) async {
    final u = user(locked: locked, lang: lang);
    final api = FakeApi()
      ..account = u
      ..plansResult = _plans
      ..sub = Subscription(premium: !locked, provider: 'google')
      ..decisionAnswer = answered == null ? null : sampleAnswer(answered);
    setup?.call(api);
    await pumpAuthApp(
      tester,
      api: api,
      prefs: {'lang': lang},
      store: MemoryTokenStore()..value = savedSession(u),
      overrides: [
        storeProvider('google').overrideWithValue(store ?? (FakeGoogleStore()..trialDays = const {'monthly': 3})),
        if (push != null) pushServiceProvider.overrideWithValue(push),
        if (bridge != null) widgetBridgeProvider.overrideWithValue(bridge),
        ...more,
      ],
    );
    return api;
  }

  ProviderContainer container(WidgetTester tester) => ProviderScope.containerOf(tester.element(find.byType(Root)));
  List<String> events(String name) => analyticsLog.events.where((e) => e == name || e.startsWith('$name ')).toList();

  testWidgets('switch off: the app opens as before and never asks for a decision', (tester) async {
    final api = await pumpApp(tester);
    expect(find.byType(Shell), findsOneWidget);
    expect(find.byType(DecisionFlow), findsNothing);
    expect(api.log, isNot(contains('decision')));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(api.log.where((c) => c == 'me'), hasLength(1));
  });

  testWidgets('closing the notification panel reloads nothing for a paywall account in its trial', (tester) async {
    final api = await open(tester, locked: false);
    final before = api.log.length;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(); // the first frame after coming back
    await tester.pump();
    expect(find.descendant(of: find.byType(Shell), matching: find.byType(CircularProgressIndicator)), findsNothing);
    await tester.pumpAndSettle();
    final after = api.log.sublist(before);
    expect(after, contains('me')); // access is still checked
    expect(after.where((c) => c.toLowerCase().contains('profile')), isEmpty);
  });

  test('an older server that says nothing about the paywall locks nobody', () {
    final u = AppUser.fromJson(readyUser.toJson()..remove('hard_paywall')..remove('locked'));
    expect(u.hardPaywall, isFalse);
    expect(u.locked, isFalse);
  });

  testWidgets('a hard-paywall account with Premium gets the app', (tester) async {
    await open(tester, locked: false, answered: 'job');
    expect(find.byType(Shell), findsOneWidget);
    expect(find.byType(DecisionFlow), findsNothing);
  });

  testWidgets('pick a decision, the messages arrive one at a time, then the locked card and the paywall', (tester) async {
    final api = await open(tester);
    expect(find.byType(Shell), findsNothing);
    expect(k('decision-title'), findsOneWidget);
    expect(events('decision_view'), ['decision_view']);
    await tester.tap(k('get-answer')); // nothing picked yet
    await tester.pump();
    expect(api.asked, isEmpty);

    await tester.tap(k('choice-job'));
    await tester.pump();
    await tester.tap(k('get-answer'));
    await tester.pump();
    await tester.pump();
    expect(k('answer-question'), findsOneWidget);
    expect(k('answer-typing'), findsOneWidget);
    expect(find.text('First message.'), findsNothing);
    await tester.pump(const Duration(milliseconds: 950));
    expect(find.text('First message.'), findsOneWidget);
    expect(find.text('Second message.'), findsNothing);
    expect(k('when-locked'), findsNothing);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 1300));
    }
    await tester.pumpAndSettle();
    expect(find.text('Third message.'), findsOneWidget);
    expect(k('when-locked'), findsOneWidget);
    expect(k('when-dates'), findsNothing);
    expect(find.textContaining('30 Jan'), findsNothing);
    expect(k('locked-tab-0'), findsNothing); // the first time, only the one button
    expect(events('decision_choice'), ['decision_choice {choice: job}']);
    expect(events('decision_answer'), ['decision_answer {choice: job, first: 1}']);

    await tapKey(tester, const ValueKey('see-dates'));
    expect(find.text('See when to take the job'), findsOneWidget);
    expect(events('paywall_view'), ['paywall_view {source: decision, choice: job}']);
    expect(api.paywallViews, 1);
    expect(events('paywall_closed'), isEmpty);

    await tester.binding.handlePopRoute(); // Back
    await tester.pumpAndSettle();
    expect(k('when-locked'), findsOneWidget);
    expect(k('locked-tab-0'), findsOneWidget);
    expect(api.asked, hasLength(1));
    // The whole way, in order, each once.
    expect(analyticsLog.events.where((e) => e.startsWith(RegExp('decision_|paywall_'))), [
      'decision_view',
      'decision_choice {choice: job}',
      'decision_answer {choice: job, first: 1}',
      'decision_dates_tap {choice: job}',
      'paywall_view {source: decision, choice: job}',
      'paywall_closed {source: decision, choice: job}',
    ]);
  });

  testWidgets('opened again it lands on the same answer, and every way on opens the paywall', (tester) async {
    final api = await open(tester, answered: 'money');
    expect(find.text('Third message.'), findsOneWidget);
    expect(k('hard-headline'), findsNothing);
    expect(k('decision-title'), findsNothing);
    for (final key in ['when-locked', 'see-dates', 'ask-bar', for (var i = 0; i < 5; i++) 'locked-tab-$i']) {
      await tapKey(tester, ValueKey(key));
      expect(find.text('See when to make your move'), findsOneWidget, reason: key);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }
    expect(api.asked, isEmpty);
    expect(find.byType(Shell), findsNothing);
    expect(events('paywall_view'), hasLength(8));
    expect(events('paywall_closed'), hasLength(8));
    expect(events('decision_dates_tap'), ['decision_dates_tap {choice: money}']); // only the button itself
    expect(events('decision_view'), isEmpty);
  });

  testWidgets('trial: the free days are the one big line, the price small under it, and there are no links', (tester) async {
    final store = FakeGoogleStore()..trialDays = const {'monthly': 3};
    await open(tester, answered: 'job', store: store);
    await tapKey(tester, const ValueKey('see-dates'));
    expect(tester.widget<Text>(k('hard-free')).data, '3 days free');
    expect(tester.widget<Text>(k('hard-free')).style!.fontSize, 36);
    expect(tester.widget<Text>(k('hard-then')).data, 'then ₹29 per month');
    expect(tester.widget<Text>(k('hard-then')).style!.fontSize, 12);
    expect(find.text('Start free trial'), findsOneWidget);
    expect(find.text('Renews monthly.'), findsOneWidget);
    expect(find.text('Cancel anytime in Google Play.'), findsOneWidget);
    expect(find.textContaining('99.00'), findsNothing); // the yearly plan is not offered
    expect(find.byType(TextButton), findsNothing);
    expect(find.byType(IconButton), findsOneWidget); // the account
  });

  testWidgets('Hindi terms keep the Google Play cancel line', (tester) async {
    await open(tester, answered: 'job', lang: 'hi');
    await tapKey(tester, const ValueKey('see-dates'));
    expect(
      find.text('हर महीने अपने आप नवीनीकृत होता है।'),
      findsOneWidget,
    );
    expect(
      find.text('Google Play में कभी भी रद्द करें।'),
      findsOneWidget,
    );
  });

  testWidgets('no trial from Google Play: nothing says free', (tester) async {
    final store = FakeGoogleStore();
    await open(tester, answered: 'marriage', store: store);
    await tapKey(tester, const ValueKey('see-dates'));
    expect(find.text('₹29 per month'), findsOneWidget);
    expect(find.text('Subscribe'), findsOneWidget);
    expect(find.textContaining(RegExp('free', caseSensitive: false)), findsNothing);
    await tapKey(tester, const ValueKey('hard-buy'));
    expect(store.boughtTrial, isFalse);
    expect(events('purchase').where((e) => e.startsWith('purchase {')).single, allOf(contains('source: decision'), contains('choice: marriage'), contains('trial: 0'), contains('currency: INR')));
    expect(events('trial_start'), isEmpty);
    expect(analyticsLog.metaTrials, isEmpty);
    expect(events('paywall_closed'), isEmpty);
  });

  testWidgets('no price: nothing can be bought until a retry works', (tester) async {
    final store = FakeGoogleStore()..failOffers = true;
    final api = await open(tester, answered: 'date', store: store);
    await tapKey(tester, const ValueKey('see-dates'));
    expect(k('hard-no-price'), findsOneWidget);
    await tester.tap(k('hard-buy'));
    await tester.pumpAndSettle();
    expect(api.bought, isEmpty);
    expect(events('paywall_price_failed'), ['paywall_price_failed {choice: date}']);
    await tapKey(tester, const ValueKey('hard-price-retry')); // fails again: still one
    expect(events('paywall_price_failed'), hasLength(1));
    store.failOffers = false;
    await tapKey(tester, const ValueKey('hard-price-retry'));
    expect(k('hard-price'), findsOneWidget);
  });

  testWidgets('closing the payment sheet stays on the paywall with no message', (tester) async {
    final api = await open(tester, answered: 'job', store: _ClosedSheet()..trialDays = const {'monthly': 3});
    await tapKey(tester, const ValueKey('see-dates'));
    await tapKey(tester, const ValueKey('hard-buy'));
    expect(k('hard-headline'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(k('purchase-failed'), findsNothing);
    expect(api.bought, isEmpty);
    expect(events('purchase_started'), ['purchase_started {plan: monthly, source: decision, choice: job, trial: 1}']);
    expect(events('purchase_cancelled'), ['purchase_cancelled {plan: monthly, source: decision, choice: job, trial: 1}']);
    expect(analyticsLog.metaTrials, isEmpty);
    expect(events('paywall_closed'), isEmpty); // still on the paywall
    expect(events('paywall_price_failed'), isEmpty);
  });

  testWidgets('a purchase that fails is reported with the choice', (tester) async {
    await open(tester, answered: 'job', store: _BrokenSheet()..trialDays = const {'monthly': 3});
    await tapKey(tester, const ValueKey('see-dates'));
    await tapKey(tester, const ValueKey('hard-buy'));
    expect(events('purchase_failed'), ['purchase_failed {plan: monthly, source: decision, choice: job, trial: 1}']);
    expect(analyticsLog.metaTrials, isEmpty);
    await tester.pump(const Duration(seconds: 6));
  });

  test('event names are within the Firebase limits', () {
    for (final e in [AnalyticsEvent.decisionView, AnalyticsEvent.decisionDatesTap, AnalyticsEvent.paywallVideoStart, AnalyticsEvent.paywallVideoEnd, AnalyticsEvent.paywallVideoMute, AnalyticsEvent.paywallVideoFailed, AnalyticsEvent.paywallPriceFailed]) {
      expect(e, matches(RegExp(r'^[a-z][a-z0-9_]{0,39}$')));
    }
  });

  testWidgets('a purchase shows the real dates first, then the app', (tester) async {
    final api = await open(tester, answered: 'job');
    api.storeTrial = true;
    await tapKey(tester, const ValueKey('see-dates'));
    await tapKey(tester, const ValueKey('hard-buy'));
    expect(api.bought, ['play-token-for-monthly']);
    expect(events('trial_start'), ['trial_start {plan: monthly, source: decision, choice: job, trial: 1}']);
    expect(analyticsLog.metaTrials, ['29.0 INR']); // the price on Google Play, not the server's
    expect(events('paywall_closed'), isEmpty);
    expect(find.byType(Shell), findsNothing);
    expect(k('hard-headline'), findsNothing);
    expect(k('when-dates'), findsOneWidget);
    expect(k('date-2027-1-30'), findsOneWidget);
    expect(k('locked-tab-0'), findsNothing);
    await tester.pump(const Duration(seconds: 6));
    await tapKey(tester, const ValueKey('open-app'));
    expect(find.byType(Shell), findsOneWidget);
    await tapKey(tester, const ValueKey('tab-4'));
    await tapKey(tester, const ValueKey('me-answer'));
    expect(k('date-2027-1-30'), findsOneWidget);
  });

  testWidgets('an earlier purchase is restored quietly when the paywall opens', (tester) async {
    final store = FakeGoogleStore();
    final api = await open(tester, answered: 'job', store: store);
    store.leftovers = const ['old-token'];
    await tapKey(tester, const ValueKey('see-dates'));
    expect(api.bought, ['old-token']);
    expect(events('paywall_closed'), isEmpty);
    expect(k('when-dates'), findsOneWidget);
  });

  for (final fails in [false, true]) {
    testWidgets('a purchase made just before the app closed unlocks on opening, with no paywall view (finishing fails: $fails)', (tester) async {
      final store = FakeGoogleStore()
        ..leftovers = const ['old-token']
        ..completeFails = fails;
      final api = await open(tester, answered: 'job', store: store);
      expect(api.bought, ['old-token']);
      expect(store.finished, fails ? isEmpty : ['old-token']);
      expect(container(tester).read(authProvider).locked, isFalse);
      expect(k('when-dates'), findsOneWidget);
      expect(api.paywallViews, 0);
      expect(events('paywall_view'), isEmpty);
      expect(analyticsLog.metaTrials, isEmpty);
      expect(find.byType(SnackBar), findsNothing);
    });
  }

  testWidgets('nothing to recover, or no answer from the server: opening stays quiet and locked', (tester) async {
    final api = await open(tester, store: FakeGoogleStore()..leftovers = const ['old-token'], setup: (a) => a.buyFails = true);
    expect(api.bought, isEmpty);
    expect(api.paywallViews, 0);
    expect(k('decision-title'), findsOneWidget);
    expect(k('purchase-failed'), findsNothing);
  });

  testWidgets('an answer about the account from before the recovery does not lock it again', (tester) async {
    late final reply = Completer<void>();
    final api = _SlowMe(() => reply.future)
      ..account = user()
      ..plansResult = _plans
      ..sub = const Subscription(premium: false, provider: 'google')
      ..decisionAnswer = sampleAnswer('job');
    await pumpAuthApp(
      tester,
      api: api,
      store: MemoryTokenStore()..value = savedSession(user()),
      overrides: [storeProvider('google').overrideWithValue(FakeGoogleStore()..leftovers = const ['old-token'])],
    );
    expect(api.bought, ['old-token']);
    expect(container(tester).read(authProvider).locked, isFalse);
    reply.complete();
    await tester.pumpAndSettle();
    expect(container(tester).read(authProvider).locked, isFalse);
  });

  testWidgets('Google failing to finish a purchase the server accepted still unlocks, and is tried again', (tester) async {
    final store = FakeGoogleStore()
      ..trialDays = const {'monthly': 3}
      ..completeFails = true;
    final api = await open(tester, answered: 'job', store: store);
    api.storeTrial = true;
    await tapKey(tester, const ValueKey('see-dates'));
    await tapKey(tester, const ValueKey('hard-buy'));
    expect(container(tester).read(authProvider).locked, isFalse);
    expect(k('when-dates'), findsOneWidget);
    expect(k('purchase-failed'), findsNothing);
    expect(events('purchase_failed'), isEmpty);
    expect(events('trial_start'), hasLength(1));
    expect(events('paywall_closed'), isEmpty);
    expect(store.finished, isEmpty);

    store
      ..completeFails = false
      ..leftovers = [api.bought.single];
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(store.finished, ['play-token-for-monthly']);
    expect(container(tester).read(authProvider).locked, isFalse);
    expect(events('trial_start'), hasLength(1));
    expect(analyticsLog.metaTrials, ['29.0 INR']); // still once
    await tester.pump(const Duration(seconds: 6));
  });

  group('the account icon', () {
    for (final screen in ['choice', 'answer', 'paywall']) {
      for (final delete in [false, true]) {
        testWidgets('${delete ? 'deletes the account' : 'signs out'} from the $screen, and leaves nothing locked behind', (tester) async {
          final bridge = FakeWidgetBridge();
          final api = await open(tester, answered: screen == 'choice' ? null : 'job', bridge: bridge, push: FakePush());
          if (screen == 'paywall') await tapKey(tester, const ValueKey('see-dates'));
          final stopped = bridge.stopped;
          await tester.tap(k('locked-account').last);
          await tester.pumpAndSettle();
          expect(k('account-sheet'), findsOneWidget);
          final (row, no, yes, call) = delete ? ('delete-account', 'delete-cancel', 'delete-confirm', 'delete') : ('sign-out', 'signout-cancel', 'signout-confirm', 'logout');
          await tapKey(tester, ValueKey(row));
          await tapKey(tester, ValueKey(no));
          expect(api.log, isNot(contains(call)));
          await tapKey(tester, ValueKey(row));
          await tapKey(tester, ValueKey(yes));
          expect(api.log, contains(call));
          if (!delete) expect(api.loggedOutPushToken, FakePush.token);
          expect(bridge.stopped, greaterThan(stopped)); // cleared at once, and again when the account is gone
          expect(bridge.shown, isFalse);
          expect(find.byType(LaunchScreen), findsOneWidget);
          for (final gone in ['account-sheet', 'locked-account', 'hard-headline', 'when-locked', 'decision-title']) {
            expect(find.byKey(ValueKey(gone), skipOffstage: false), findsNothing, reason: gone);
          }
          expect(Navigator.of(tester.element(find.byType(LaunchScreen))).canPop(), isFalse);
          expect(events('paywall_closed'), isEmpty); // not walking away from the price
          await tester.pump(const Duration(seconds: 6));
        });
      }
    }

    testWidgets('a delete that fails says so and stays', (tester) async {
      await open(tester, answered: 'job', setup: (a) => a.deleteFails = true);
      await tapKey(tester, const ValueKey('locked-account'));
      await tapKey(tester, const ValueKey('delete-account'));
      await tapKey(tester, const ValueKey('delete-confirm'));
      expect(find.text('Could not delete the account. Please try again.'), findsOneWidget);
      expect(container(tester).read(authProvider).locked, isTrue);
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('is gone once paid', (tester) async {
      await open(tester, answered: 'job');
      expect(k('locked-account'), findsOneWidget);
      await tapKey(tester, const ValueKey('see-dates'));
      await tapKey(tester, const ValueKey('hard-buy'));
      expect(k('when-dates'), findsOneWidget);
      expect(k('locked-account'), findsNothing);
      await tester.pump(const Duration(seconds: 6));
    });
  });

  testWidgets('when the trial ends the app closes back to the locked answer', (tester) async {
    final bridge = FakeWidgetBridge();
    final api = await open(tester, locked: false, answered: 'job', bridge: bridge);
    await tapKey(tester, const ValueKey('tab-4'));
    await tapKey(tester, const ValueKey('me-answer'));
    api
      ..account = user()
      ..sub = const Subscription(premium: false, provider: 'google');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.byType(Shell), findsNothing);
    expect(k('when-locked'), findsOneWidget);
    expect(find.textContaining('30 Jan'), findsNothing);
    expect(bridge.stopped, 1);
  });

  testWidgets('Quick Ask is off while locked and on again after paying', (tester) async {
    final calls = <String>[];
    const channel = MethodChannel('test/locked_quick_ask');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (c) async {
      calls.add(c.method);
      return null;
    });
    await open(tester, answered: 'job', more: [quickAskChannelProvider.overrideWithValue(channel)]);
    expect(calls, isNot(contains('prepare')));
    await tapKey(tester, const ValueKey('see-dates'));
    await tapKey(tester, const ValueKey('hard-buy'));
    expect(calls, contains('prepare'));
  });

  testWidgets('a notification tap cannot pass the lock', (tester) async {
    final push = FakePush();
    await open(tester, answered: 'job', push: push);
    for (final action in ['chat', 'chart', 'today', 'sounds']) {
      push.tap(action);
      await tester.pumpAndSettle();
      expect(find.byType(Shell), findsNothing, reason: action);
      expect(k('when-locked'), findsOneWidget, reason: action);
    }
    push.tap('premium');
    await tester.pumpAndSettle();
    expect(k('hard-headline'), findsOneWidget);
  });

  testWidgets('a date asks for the day and what it is for', (tester) async {
    final api = await open(tester);
    await tapKey(tester, const ValueKey('choice-date'));
    await tapKey(tester, const ValueKey('plan-travel'));
    await tapKey(tester, const ValueKey('plan-date'));
    final day = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
    Navigator.of(tester.element(find.byType(DateSheet))).pop(day);
    await tester.pumpAndSettle();
    await tester.tap(k('plan-done'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pumpAndSettle();
    expect(api.asked.single, {'choice': 'date', 'partner': null, 'date': day, 'task': 'travel'});
  });

  testWidgets('marriage asks for the other person, and leaving that page asks nothing', (tester) async {
    final api = await open(tester);
    await tapKey(tester, const ValueKey('choice-love'));
    await tapKey(tester, const ValueKey('love-marriage'));
    await tapKey(tester, const ValueKey('get-answer'));
    expect(k('person-name').evaluate().isNotEmpty || find.byType(TextField).evaluate().isNotEmpty, isTrue);
    expect(find.text('See our match'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(k('love-marriage'), findsOneWidget); // back on the question they left
    expect(api.asked, isEmpty);
  });

  testWidgets('a failed request says so and can be tried again', (tester) async {
    final api = await open(tester);
    api.decisionFails = true;
    await tapKey(tester, const ValueKey('choice-job'));
    await tapKey(tester, const ValueKey('get-answer'));
    expect(k('decision-failed'), findsOneWidget);
    api.decisionFails = false;
    await tester.tap(k('get-answer'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pumpAndSettle();
    expect(k('when-locked'), findsOneWidget);
  });

  testWidgets('no connection on opening shows a retry, not the app', (tester) async {
    final api = await open(tester, answered: 'job', setup: (a) => a.decisionFails = true);
    expect(k('decision-error'), findsOneWidget);
    expect(find.byType(Shell), findsNothing);
    api.decisionFails = false;
    await tapKey(tester, const ValueKey('decision-retry'));
    expect(k('when-locked'), findsOneWidget);
  });

  testWidgets('the server switching it off opens the app', (tester) async {
    await open(tester, answered: 'job', setup: (a) => a.hardPaywallOff = true);
    expect(find.byType(Shell), findsOneWidget);
  });

  testWidgets('the next person to sign in never sees the answer before theirs', (tester) async {
    final api = await open(tester, answered: 'job');
    container(tester).read(authProvider.notifier).sessionEnded();
    await tester.pumpAndSettle();
    expect(find.byType(DecisionFlow), findsNothing);
    api
      ..decisionAnswer = null
      ..loginResult = AppUser.fromJson({...user().toJson(), 'id': 'u2'});
    await container(tester).read(authProvider.notifier).signIn();
    await tester.pump();
    expect(find.text('First message.'), findsNothing);
    await tester.pumpAndSettle();
    expect(k('decision-title'), findsOneWidget);
  });

  testWidgets('everything is in Hindi, and fits a small phone with large text', (tester) async {
    await open(tester, answered: 'job', lang: 'hi');
    tester.view.physicalSize = const Size(960, 1700); // 320 dp wide
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('पहला संदेश।'), 60, scrollable: find.byType(Scrollable).first);
    expect(find.text('मेरी तारीखें देखें'), findsOneWidget);
    await tapKey(tester, const ValueKey('see-dates'));
    expect(tester.takeException(), isNull);
    expect(find.text('3 दिन मुफ़्त'), findsOneWidget);
    expect(find.text('फिर ₹29 हर महीने'), findsOneWidget);
  });

  test('a locked answer has no dates in it', () {
    final d = Decision.fromJson({
      'locked': true,
      'answer': {
        'choice': 'job', 'task': null, 'date': null,
        'question': {'en': 'q', 'hi': 'q'},
        'messages': [for (var i = 0; i < 3; i++) {'en': 'm', 'hi': 'm'}],
        'when_line': {'en': 'w', 'hi': 'w'},
        'when': null,
      },
    });
    expect(d.answer!.when, isNull);
  });
}
