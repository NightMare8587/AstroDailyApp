import 'dart:async';

import 'package:astrodaily/core/api/api_client.dart';
import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/billing/store.dart';
import 'package:astrodaily/core/state/auth.dart';
import 'package:astrodaily/core/state/billing.dart';
import 'package:astrodaily/core/state/purchase_note.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';
import 'quick_ask_test.dart' show appContainer;

const _free = Subscription(premium: false, provider: 'razorpay');

Subscription _premium({String plan = 'monthly', bool trial = true}) =>
    Subscription(premium: true, plan: plan, trial: trial, provider: 'razorpay', source: 'razorpay');

const _monthly = Plan(id: 'monthly', periodDays: 30, priceInr: 49, trialDays: 1);

class _Api extends FakeApi {
  _Api() {
    sub = _free;
  }

  @override
  Future<Subscription> buy(String? productId, String purchaseToken, {RenewalPrice? shownPrice}) async {
    if (buyFails) throw ApiException('status', status: 503);
    bought.add(purchaseToken);
    return sub = _premium();
  }
}

/// A payment sheet the test answers when it likes (or never: the app was restarted).
class _Sheet implements Store {
  late Completer<String?> answer; // made in [purchase], inside the test's own clock
  Object? refuses;
  List<String> left = const [];

  @override
  Future<Map<String, StoreOffer>> offers() async => const {};

  @override
  Future<String?> purchase(Plan plan, {required bool trial, required Future<bool> Function() confirm}) async {
    if (refuses != null) throw refuses!;
    return (answer = Completer<String?>()).future;
  }

  @override
  Future<void> complete(String token) async {}

  @override
  Future<List<String>> unfinished() async => left;
}

void main() {
  late DateTime clock;
  late _Api api;
  late _Sheet sheet;

  setUp(() {
    clock = DateTime(2026, 1, 4, 10);
    api = _Api();
    sheet = _Sheet();
  });

  Future<void> open(WidgetTester tester, {Map<String, Object> prefs = const {}}) =>
      pumpApp(tester, api: api, prefs: prefs, overrides: [purchaseClockProvider.overrideWithValue(() => clock)]);

  SubscriptionController controller(WidgetTester tester) => appContainer(tester).read(subscriptionProvider.notifier);

  // A record, so the async helper does not wait for the payment itself.
  Future<(Future<BuyResult>,)> tapBuy(WidgetTester tester, {bool trial = true}) async {
    final result = controller(tester).buy(_monthly, sheet,
        trial: trial,
        confirm: () async => true,
        provider: 'razorpay',
        amount: 49,
        currency: 'INR',
        params: const {'plan': 'monthly', 'source': 'me'});
    await tester.pumpAndSettle();
    return (result,);
  }

  Future<void> resume(WidgetTester tester) async {
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused, AppLifecycleState.hidden,
        AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
  }

  List<String> counted() => analyticsLog.events.where((e) => e.startsWith('trial_start') || e.startsWith('purchase {')).toList();

  Future<String?> saved() async => (await SharedPreferences.getInstance()).getString('purchase_notes');

  void expectOneTrial() {
    expect(counted(), ['trial_start {plan: monthly, source: me}']);
    expect(analyticsLog.metaTrials, ['49.0 INR']);
  }

  testWidgets('the normal answer is counted once', (tester) async {
    await open(tester);
    final (result,) = await tapBuy(tester);
    expect(await saved(), isNotNull); // saved before the sheet answers
    sheet.answer.complete('token-1');
    await tester.pumpAndSettle();
    expect(await result, BuyResult.bought);
    await resume(tester);
    expectOneTrial();
    expect(await saved(), isNull);
  });

  testWidgets('without a trial it is one purchase event and nothing for Meta', (tester) async {
    await open(tester);
    api.sub = _premium(trial: false);
    final note = PurchaseNote(userId: readyUser.id, plan: 'monthly', trial: false, provider: 'razorpay', amount: 49, currency: 'INR',
        params: const {'plan': 'monthly', 'source': 'me'}, startedAt: clock);
    await appContainer(tester).read(purchaseNotesProvider).add(note);
    await resume(tester);
    await resume(tester);
    expect(counted(), ['purchase {plan: monthly, source: me, value: 49.0, currency: INR}']);
    expect(analyticsLog.metaTrials, isEmpty);
  });

  testWidgets('only the webhook: seen on resume, and the answer arriving later does not count it again', (tester) async {
    await open(tester);
    final (result,) = await tapBuy(tester);
    api.sub = _premium();
    await resume(tester);
    expectOneTrial();
    sheet.answer.complete('token-1');
    await tester.pumpAndSettle();
    expect(await result, BuyResult.bought);
    expectOneTrial();
  });

  testWidgets('after a restart', (tester) async {
    await open(tester);
    await tapBuy(tester); // the sheet never answers
    final note = (await saved())!;
    await tester.pumpWidget(const SizedBox());
    api.sub = _premium();
    await open(tester, prefs: {'purchase_notes': note});
    await resume(tester);
    expectOneTrial();
    expect(await saved(), isNull);
  });

  testWidgets('409 after a payment the phone never heard about', (tester) async {
    await open(tester);
    var (result,) = await tapBuy(tester);
    sheet.answer.complete(null); // the sheet looked closed, but it had paid
    await tester.pumpAndSettle();
    expect(await result, BuyResult.cancelled);
    api.sub = _premium();
    sheet.refuses = ApiException('You already have Premium.', status: 409);
    (result,) = await tapBuy(tester);
    expect(await result, BuyResult.alreadyPremium);
    await tester.pumpAndSettle();
    expectOneTrial();
  });

  testWidgets('a second phone is never counted', (tester) async {
    await open(tester);
    api.sub = _premium(); // bought elsewhere; this phone still thinks it is free
    sheet.refuses = ApiException('You already have Premium.', status: 409);
    expect(await (await tapBuy(tester)).$1, BuyResult.alreadyPremium);
    await resume(tester);
    expect(counted(), isEmpty);
    expect(analyticsLog.metaTrials, isEmpty);
  });

  testWidgets('recover() hands over the purchase and counts it once', (tester) async {
    await open(tester);
    final (result,) = await tapBuy(tester);
    api.buyFails = true;
    final failed = expectLater(result, throwsA(isA<ApiException>()));
    sheet.answer.complete('token-1');
    await tester.pumpAndSettle();
    await failed;
    api.buyFails = false;
    sheet.left = ['token-1'];
    await controller(tester).recover([sheet]);
    await tester.pumpAndSettle();
    await controller(tester).recover([sheet]);
    expectOneTrial();
  });

  testWidgets('a closed sheet keeps the note for a while, then drops it', (tester) async {
    await open(tester);
    final (result,) = await tapBuy(tester);
    sheet.answer.complete(null);
    await tester.pumpAndSettle();
    await result;
    await resume(tester);
    expect(await saved(), isNotNull); // not at once
    clock = clock.add(const Duration(hours: 2));
    await resume(tester);
    expect(await saved(), isNull);
    api.sub = _premium();
    await resume(tester);
    expect(counted(), isEmpty);
  });

  testWidgets('a note older than 48 hours is not counted', (tester) async {
    await open(tester);
    await tapBuy(tester);
    api.sub = _premium();
    clock = clock.add(const Duration(hours: 49));
    await resume(tester);
    appContainer(tester).invalidate(subscriptionProvider);
    appContainer(tester).read(subscriptionProvider);
    await tester.pumpAndSettle();
    expect(counted(), isEmpty);
  });

  testWidgets('a note that does not match is dropped, not counted', (tester) async {
    await open(tester);
    await tapBuy(tester);
    api.sub = _premium(plan: 'yearly');
    await resume(tester);
    expect(await saved(), isNull);
    expect(counted(), isEmpty);
  });

  testWidgets('signing out clears the note', (tester) async {
    await open(tester);
    await tapBuy(tester);
    await appContainer(tester).read(authProvider.notifier).signOut();
    await tester.pumpAndSettle();
    expect(await saved(), isNull);
  });

  testWidgets('hard paywall: unlocked by the server on resume, the subscription is read again', (tester) async {
    const locked = AppUser(
        id: 'u1', email: 'asha@example.com', name: 'Asha Verma', firstName: 'Asha', lastName: 'Verma', dateOfBirth: '1990-01-02',
        onboarded: true, consentVersion: consentVersion, hardPaywall: true, locked: true);
    api.loginResult = locked;
    await pumpAuthApp(tester,
        api: api, settle: false,
        overrides: [purchaseClockProvider.overrideWithValue(() => clock)]);
    await appContainer(tester).read(authProvider.notifier).signIn();
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect((await appContainer(tester).read(subscriptionProvider.future)).premium, isFalse);
    api.sub = _premium();
    api.account = locked.withAccess(hardPaywall: true, locked: false);
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect((await appContainer(tester).read(subscriptionProvider.future)).premium, isTrue);
    await tester.pumpWidget(const SizedBox());
  });
}
