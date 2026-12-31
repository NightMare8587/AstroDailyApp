import 'package:astrodaily/core/api/api_client.dart';
import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/billing/store.dart';
import 'package:astrodaily/core/state/billing.dart';
import 'package:astrodaily/features/premium/paywall_price.dart';
import 'package:astrodaily/features/premium/purchase.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

class _BrokenPlay extends _RefusingStore {
  _BrokenPlay() : super(() {});

  @override
  Future<List<String>> unfinished() async => throw StateError('no Play here');
}

/// Razorpay when the server refuses a new checkout because this person has already paid.
class _RefusingStore implements Store {
  _RefusingStore(this.onRefuse);
  final void Function() onRefuse;

  @override
  Future<Map<String, StoreOffer>> offers() async => const {};

  @override
  Future<String?> purchase(
    Plan plan, {
    required bool trial,
    required Future<bool> Function() confirm,
  }) async {
    onRefuse();
    throw ApiException('You already have Premium.', status: 409);
  }

  @override
  Future<void> complete(String token) async {}

  @override
  Future<List<String>> unfinished() async => const [];
}

void main() {
  Finder k(String key) => find.byKey(ValueKey(key));
  const free = Subscription(premium: false, provider: 'fake');

  Future<void> tapBuyRefused(
    WidgetTester tester, {
    required Subscription after,
  }) async {
    final api = FakeApi()..sub = free;
    await pumpApp(
      tester,
      api: api,
      overrides: [
        storeProvider(
          'fake',
        ).overrideWithValue(_RefusingStore(() => api.sub = after)),
      ],
    );
    await tapKey(tester, const ValueKey('tab-4'));
    for (final key in ['me-premium', 'buy']) {
      await tester.ensureVisible(k(key));
      await tester.pumpAndSettle();
      await tester.tap(k(key));
      await tester.pumpAndSettle();
    }
  }

  testWidgets(
    'buying again after a payment the phone never heard about opens Premium',
    (tester) async {
      await tapBuyRefused(
        tester,
        after: const Subscription(
          premium: true,
          plan: 'monthly',
          autoRenewing: true,
          trial: true,
          source: 'razorpay',
          provider: 'fake',
        ),
      );
      expect(k('purchase-failed'), findsNothing);
      expect(find.text('Premium is now active.'), findsOneWidget);
      // It was paid for earlier: counting it again would double the trial.
      expect(analyticsLog.events.where((e) => e.startsWith('trial_start') || e.startsWith('purchase ') || e == 'purchase'), isEmpty);
      expect(analyticsLog.metaTrials, isEmpty);
    },
  );

  testWidgets('purchasePlan still returns true when Premium was paid for already', (tester) async {
    final api = FakeApi()
      ..sub = free
      ..plansResult = const Plans(provider: 'razorpay', plans: [Plan(id: 'monthly', periodDays: 30, priceInr: 49, trialDays: 1)]);
    late BuildContext context;
    late WidgetRef ref;
    await pumpApp(tester, api: api, overrides: [
      storeProvider('razorpay').overrideWithValue(_RefusingStore(() => api.sub = const Subscription(premium: true, provider: 'razorpay'))),
    ]);
    tester.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute<void>(
          builder: (_) => Consumer(builder: (c, r, _) {
            context = c;
            ref = r;
            return const Scaffold();
          }),
        ));
    await tester.pumpAndSettle();
    final ok = await purchasePlan(context, ref,
        plans: api.plansResult,
        plan: api.plansResult.plans.single,
        price: PaywallPrice.fake(49),
        trial: true,
        source: 'test');
    await tester.pumpAndSettle();
    expect(ok, isTrue);
    expect(analyticsLog.events.where((e) => e.startsWith('trial_start')), isEmpty);
    expect(analyticsLog.metaTrials, isEmpty);
  });

  testWidgets('a refusal without Premium still says the purchase failed', (
    tester,
  ) async {
    await tapBuyRefused(tester, after: free);
    expect(k('purchase-failed'), findsOneWidget);
  });

  testWidgets(
    'a Razorpay payment the server never got is handed over when the app opens again',
    (tester) async {
      const token = 'rzp:pay_1:abc:sub_1';
      final api = FakeApi()
        ..plansResult = const Plans(provider: 'razorpay', plans: [])
        ..sub = free;
      await pumpApp(
        tester,
        api: api,
        prefs: {'purchase_unfinished': readyUser.id, 'razorpay_unsent': token},
        overrides: [storeProvider('google').overrideWithValue(_BrokenPlay())],
      );
      expect(api.bought, [token]);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('razorpay_unsent'), isNull);
    },
  );
}
