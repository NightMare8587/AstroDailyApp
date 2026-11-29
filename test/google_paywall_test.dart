import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/billing/store.dart';
import 'package:astrodaily/core/state/billing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

class FakeGoogleStore implements Store {
  final finished = <String>[];
  List<String> leftovers = const [];

  @override
  Future<String?> purchase(Plan plan, {required bool trial, required Future<bool> Function() confirm}) async => 'play-token-for-${plan.id}';

  @override
  Future<void> complete(String token) async => finished.add(token);

  @override
  Future<List<String>> unfinished() async => leftovers;

  @override
  Future<Map<String, String>> prices() async => const {'monthly': '₹49.00', 'yearly': '₹399.00 '};
}

void main() {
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
    expect(find.textContaining('₹399.00'), findsOneWidget); // the store's text, not our record

    await tester.ensureVisible(k('buy'));
    await tester.tap(k('buy'));
    await tester.pumpAndSettle();
    expect(api.bought, ['play-token-for-yearly']);
    expect(store.finished, ['play-token-for-yearly']);
    expect(k('premium-status'), findsOneWidget);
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
