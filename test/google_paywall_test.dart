import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/billing/store.dart';
import 'package:astrodaily/core/state/billing.dart';
import 'package:astrodaily/features/premium/paywall_parts.dart' show priceNumber;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

class FakeGoogleStore implements Store {
  final finished = <String>[];
  List<String> leftovers = const [];
  bool? boughtTrial;

  @override
  Future<String?> purchase(Plan plan, {required bool trial, required Future<bool> Function() confirm}) async {
    boughtTrial = trial;
    return 'play-token-for-${plan.id}';
  }

  @override
  Future<void> complete(String token) async => finished.add(token);

  @override
  Future<List<String>> unfinished() async => leftovers;

  Map<String, String> storePrices = const {'monthly': '₹49.00', 'yearly': '₹399.00 '};
  Map<String, int> trialDays = const {};

  @override
  Future<Map<String, StoreOffer>> offers() async =>
      storePrices.map((id, price) => MapEntry(id, (price: price, trialDays: trialDays[id])));
}

void main() {
  test('the number in a store price text', () {
    expect(priceNumber('₹99.00'), 99);
    expect(priceNumber('₹1,299.00'), 1299);
    expect(priceNumber('₹1,299'), 1299);
    expect(priceNumber('99,00 ₹'), 99);
    expect(priceNumber('Free'), isNull);
    expect(priceNumber(null), isNull);
  });

  Finder k(String key) => find.byKey(ValueKey(key));
  final plans = const Plans(provider: 'google', plans: [
    Plan(id: 'monthly', periodDays: 30, priceInr: 49, trialDays: 7),
    Plan(id: 'yearly', periodDays: 365, priceInr: 399, trialDays: 7),
  ]);

  testWidgets('with Google Play the page shows the store\'s price and a purchase is finished once the server has it', (tester) async {
    final store = FakeGoogleStore();
    final api = FakeApi()
      ..plansResult = plans
      ..sub = const Subscription(premium: false, provider: 'google');
    await pumpApp(tester, api: api, overrides: [storeProvider('google').overrideWithValue(store)]);
    await tester.tap(k('tab-4'));
    await tester.pumpAndSettle();
    await tapKey(tester, const ValueKey('me-premium'));
    expect(find.textContaining('₹399.00'), findsAtLeastNWidgets(1)); // the store's text, not our record
    expect(find.text('Start free trial'), findsNothing);

    await tapKey(tester, const ValueKey('buy'));
    expect(api.bought, ['play-token-for-yearly']);
    expect(store.boughtTrial, isFalse);
    expect(analyticsLog.events, contains('purchase {plan: yearly, source: me, value: 399.0, currency: INR}'));
    expect(analyticsLog.events.where((event) => event.startsWith('trial_start ')), isEmpty);
    expect(store.finished, ['play-token-for-yearly']);
    expect(k('premium-status'), findsOneWidget);
  });

  testWidgets('the selected Play plan controls the trial copy and purchase', (tester) async {
    final store = FakeGoogleStore()..trialDays = const {'monthly': 14};
    final api = FakeApi()
      ..plansResult = plans
      ..sub = const Subscription(premium: false, provider: 'google');
    await pumpApp(tester, api: api, overrides: [storeProvider('google').overrideWithValue(store)]);
    await tapKey(tester, const ValueKey('tab-4'));
    await tapKey(tester, const ValueKey('me-premium'));
    expect(find.text('Start free trial'), findsNothing);
    await tapKey(tester, const ValueKey('plan-monthly'));
    expect(find.text('14 days free, then ₹49.00'), findsOneWidget);
    expect(find.text('Start free trial'), findsOneWidget);
    await tapKey(tester, const ValueKey('buy'));
    expect(api.bought, ['play-token-for-monthly']);
    expect(store.boughtTrial, isTrue);
    expect(analyticsLog.events, contains('purchase_started {plan: monthly, source: me}'));
    expect(analyticsLog.events, contains('trial_start {plan: monthly, source: me}'));
    expect(analyticsLog.events.where((event) => event.startsWith('purchase ')), isEmpty);
  });

  testWidgets('the saving and the per-month price come from the store prices, not the server record', (tester) async {
    final store = FakeGoogleStore()..storePrices = const {'monthly': '₹29.00', 'yearly': '₹99.00'}; // the server still says 49 and 399
    final api = FakeApi()
      ..plansResult = plans
      ..sub = const Subscription(premium: false, provider: 'google');
    await pumpApp(tester, api: api, overrides: [storeProvider('google').overrideWithValue(store)]);
    await tester.tap(k('tab-4'));
    await tester.pumpAndSettle();
    await tapKey(tester, const ValueKey('me-premium'));
    expect(find.text('Save 72%'), findsOneWidget);
    expect(find.text('₹8 a month'), findsOneWidget);
  });

  testWidgets('opening the page hands over a purchase the server never heard about', (tester) async {
    final store = FakeGoogleStore()..leftovers = ['left-over-token-1234'];
    final api = FakeApi()
      ..plansResult = plans
      ..sub = const Subscription(premium: false, provider: 'google');
    await pumpApp(tester, api: api, overrides: [storeProvider('google').overrideWithValue(store)]);
    await tester.tap(k('tab-4'));
    await tester.pumpAndSettle();
    await tapKey(tester, const ValueKey('me-premium'));
    await tester.pumpAndSettle();
    expect(api.bought, ['left-over-token-1234']);
    expect(store.finished, ['left-over-token-1234']);
    expect(k('premium-status'), findsOneWidget);
  });
}
