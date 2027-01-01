import 'dart:async';

import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/billing/store.dart';
import 'package:astrodaily/core/state/billing.dart';
import 'package:astrodaily/features/premium/paywall_price.dart'
    show PaywallPrice, priceNumber;
import 'package:astrodaily/features/premium/premium_button.dart';
import 'package:astrodaily/features/premium/price_shimmer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

class FakeGoogleStore implements Store {
  final finished = <String>[];
  List<String> leftovers = const [];
  bool? boughtTrial;

  @override
  Future<String?> purchase(
    Plan plan, {
    required bool trial,
    required Future<bool> Function() confirm,
  }) async {
    boughtTrial = trial;
    return 'play-token-for-${plan.id}';
  }

  @override
  Future<void> complete(String token) async {
    if (completeFails) throw StateError('Google Play is away');
    finished.add(token);
  }

  bool completeFails = false;

  @override
  Future<List<String>> unfinished() async => leftovers;

  Map<String, String> storePrices = const {
    'monthly': '₹29.00',
    'yearly': '₹99.00',
  };
  Completer<void>? pendingOffers;
  bool failOffers = false;
  int offerRequests = 0;
  Map<String, int> trialDays = const {};

  @override
  Future<Map<String, StoreOffer>> offers() async {
    offerRequests++;
    await pendingOffers?.future;
    if (failOffers) throw StateError('Play offers unavailable');
    String? codeFor(String price) {
      if (price.contains('₹') || price.contains('INR')) return 'INR';
      if (price.contains('€') || price.contains('EUR')) return 'EUR';
      if (price.contains('£') || price.contains('GBP')) return 'GBP';
      if (price.contains('CA\$')) return 'CAD';
      if (price.contains('A\$')) return 'AUD';
      if (price.contains('\$') || price.contains('USD')) return 'USD';
      if (price.contains('¥') || price.contains('JPY')) return 'JPY';
      if (price.contains('AED')) return 'AED';
      return null;
    }

    return storePrices.map((id, price) {
      final amount = priceNumber(price);
      final code = codeFor(price);
      return MapEntry(
        id,
        StoreOffer(
          price: price,
          trialDays: trialDays[id],
          amount: amount,
          amountMicros: amount == null ? null : (amount * 1000000).round(),
          currencyCode: code,
        ),
      );
    });
  }
}

void main() {
  test('the number in a store price text', () {
    expect(priceNumber('₹99.00'), 99);
    expect(priceNumber('₹1,299.00'), 1299);
    expect(priceNumber('₹1,299'), 1299);
    expect(priceNumber('99,00 ₹'), 99);
    expect(priceNumber('1 299,50 €'), 1299.5);
    expect(priceNumber('Free'), isNull);
    expect(priceNumber(null), isNull);
  });

  test('Play prices keep their own text and only drop a trailing zero fraction', () {
    String? textOf(String price, {double? amount, String? currency}) =>
        PaywallPrice.fromPlay(StoreOffer(price: price, amount: amount, currencyCode: currency))?.text;
    expect(textOf('₹299.00', amount: 299, currency: 'INR'), '₹299');
    expect(textOf('₹1,299.00', amount: 1299, currency: 'INR'), '₹1,299');
    expect(textOf(r'$4.99', amount: 4.99, currency: 'USD'), r'$4.99');
    expect(textOf('1.299,00 €', amount: 1299, currency: 'EUR'), '1.299 €');
    expect(textOf('Rp 49.000', amount: 49000, currency: 'IDR'), 'Rp 49.000');
    expect(textOf('¥1,000', amount: 1000, currency: 'JPY'), '¥1,000');
    expect(textOf('KWD 1.500', amount: 1.5, currency: 'KWD'), 'KWD 1.500');
    expect(textOf('₹29.00'), '₹29');
  });

  test('Play supplies the currency for prices with an ambiguous symbol', () {
    final price = PaywallPrice.fromPlay(
      const StoreOffer(price: r'$12.30', amount: 12.30, currencyCode: 'CAD'),
    );
    expect(price?.analytics, {'value': 12.3, 'currency': 'CAD'});
  });

  Finder k(String key) => find.byKey(ValueKey(key));
  final plans = const Plans(
    provider: 'google',
    plans: [
      Plan(id: 'monthly', periodDays: 30, priceInr: 49, trialDays: 7),
      Plan(id: 'yearly', periodDays: 365, priceInr: 399, trialDays: 7),
    ],
  );

  Future<void> openPlayPaywall(
    WidgetTester tester,
    FakeGoogleStore store,
  ) async {
    await pumpApp(
      tester,
      api: FakeApi()
        ..plansResult = plans
        ..sub = const Subscription(premium: false, provider: 'google'),
      overrides: [storeProvider('google').overrideWithValue(store)],
    );
    await tapKey(tester, const ValueKey('tab-4'));
    final premium = k('me-premium');
    await tester.ensureVisible(premium);
    await tester.pumpAndSettle();
    await tester.tap(premium);
    await tester.pump();
  }

  testWidgets(
    'Google loading shimmers over both price cards and the disabled buy button',
    (tester) async {
      final store = FakeGoogleStore()..pendingOffers = Completer<void>();
      await openPlayPaywall(tester, store);
      await tester.pump(const Duration(milliseconds: 350));
      expect(
        find.descendant(
          of: k('plan-monthly'),
          matching: find.byType(PriceShimmer),
        ),
        findsWidgets,
      );
      expect(
        find.descendant(
          of: k('plan-yearly'),
          matching: find.byType(PriceShimmer),
        ),
        findsWidgets,
      );
      expect(k('buy-price-shimmer'), findsOneWidget);
      expect(tester.widget<InkWell>(k('buy')).onTap, isNull);
      expect(
        tester
            .widget<Opacity>(
              find.descendant(
                of: find.byType(PremiumButton),
                matching: find.byType(Opacity),
              ),
            )
            .opacity,
        1,
      );
      expect(find.textContaining(RegExp(r'₹(?:49|399)(?!\d)')), findsNothing);
      expect(k('plan-save'), findsNothing);
      expect(find.textContaining('a month'), findsNothing);

      store.pendingOffers!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(PriceShimmer), findsNothing);
      expect(find.text('₹29'), findsOneWidget);
      expect(find.text('₹99'), findsOneWidget);
      expect(tester.widget<InkWell>(k('buy')).onTap, isNotNull);
    },
  );

  testWidgets('reduced motion keeps the loading placeholders static', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final store = FakeGoogleStore()..pendingOffers = Completer<void>();
    await openPlayPaywall(tester, store);
    await tester.pumpAndSettle();
    expect(find.byType(PriceShimmer), findsWidgets);
    expect(tester.widget<InkWell>(k('buy')).onTap, isNull);
    store.pendingOffers!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets(
    'failed Google prices show Retry and do not enable the missing plan',
    (tester) async {
      final store = FakeGoogleStore()..failOffers = true;
      await openPlayPaywall(tester, store);
      await tester.pumpAndSettle();
      expect(find.text('Could not load prices'), findsWidgets);
      expect(tester.widget<InkWell>(k('buy')).onTap, isNull);
      expect(find.textContaining(RegExp(r'₹(?:49|399)(?!\d)')), findsNothing);
      expect(k('plan-save'), findsNothing);

      store
        ..failOffers = false
        ..storePrices = const {'monthly': '₹29.00'};
      await tapKey(tester, const ValueKey('prices-retry'));
      expect(store.offerRequests, 2);
      expect(find.text('₹29'), findsOneWidget);
      expect(find.text('Could not load prices'), findsOneWidget);
      expect(tester.widget<InkWell>(k('buy')).onTap, isNull);
      await tapKey(tester, const ValueKey('plan-monthly'));
      expect(tester.widget<InkWell>(k('buy')).onTap, isNotNull);
      expect(k('plan-save'), findsNothing);
    },
  );

  testWidgets(
    'a Google purchase with an unparseable price omits value and currency',
    (tester) async {
      final store = FakeGoogleStore()
        ..storePrices = const {'yearly': 'Play price'};
      await openPlayPaywall(tester, store);
      await tester.pumpAndSettle();
      expect(k('plan-save'), findsNothing);
      expect(find.textContaining('a month'), findsNothing);
      await tapKey(tester, const ValueKey('buy'));
      expect(
        analyticsLog.events.where((event) => event.startsWith('purchase ')),
        ['purchase {plan: yearly, source: me}'],
      );
    },
  );

  testWidgets(
    'with Google Play the page shows the store\'s price and a purchase is finished once the server has it',
    (tester) async {
      final store = FakeGoogleStore();
      final api = FakeApi()
        ..plansResult = plans
        ..sub = const Subscription(premium: false, provider: 'google');
      await pumpApp(
        tester,
        api: api,
        overrides: [storeProvider('google').overrideWithValue(store)],
      );
      await tester.tap(k('tab-4'));
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('me-premium'));
      expect(find.text('₹29'), findsOneWidget);
      expect(find.text('₹99'), findsOneWidget);
      expect(find.textContaining(RegExp(r'₹(?:49|399)(?!\d)')), findsNothing);
      expect(find.text('Start free trial'), findsNothing);

      await tapKey(tester, const ValueKey('buy'));
      expect(api.bought, ['play-token-for-yearly']);
      expect(store.boughtTrial, isFalse);
      expect(
        analyticsLog.events,
        contains(
          'purchase {plan: yearly, source: me, value: 99.0, currency: INR}',
        ),
      );
      expect(
        analyticsLog.events.where((event) => event.startsWith('trial_start ')),
        isEmpty,
      );
      expect(store.finished, ['play-token-for-yearly']);
      expect(k('premium-status'), findsOneWidget);
    },
  );

  testWidgets('the selected Play plan controls the trial copy and purchase', (
    tester,
  ) async {
    final store = FakeGoogleStore()..trialDays = const {'monthly': 14};
    final api = FakeApi()
      ..storeTrial = true
      ..plansResult = plans
      ..sub = const Subscription(premium: false, provider: 'google');
    await pumpApp(
      tester,
      api: api,
      overrides: [storeProvider('google').overrideWithValue(store)],
    );
    await tapKey(tester, const ValueKey('tab-4'));
    await tapKey(tester, const ValueKey('me-premium'));
    expect(find.text('Start free trial'), findsNothing);
    await tapKey(tester, const ValueKey('plan-monthly'));
    expect(find.text('14 days free, then ₹29'), findsOneWidget);
    expect(find.text('Start free trial'), findsOneWidget);
    await tapKey(tester, const ValueKey('buy'));
    expect(api.bought, ['play-token-for-monthly']);
    expect(store.boughtTrial, isTrue);
    expect(
      analyticsLog.events,
      contains('purchase_started {plan: monthly, source: me}'),
    );
    expect(
      analyticsLog.events,
      contains('trial_start {plan: monthly, source: me}'),
    );
    expect(
      analyticsLog.events.where((event) => event.startsWith('purchase ')),
      isEmpty,
    );
  });

  testWidgets(
    'the saving and the per-month price come from the store prices, not the server record',
    (tester) async {
      final store = FakeGoogleStore()
        ..storePrices = const {
          'monthly': '₹29.00',
          'yearly': '₹99.00',
        }; // the server still says 49 and 399
      final api = FakeApi()
        ..plansResult = plans
        ..sub = const Subscription(premium: false, provider: 'google');
      await pumpApp(
        tester,
        api: api,
        overrides: [storeProvider('google').overrideWithValue(store)],
      );
      await tester.tap(k('tab-4'));
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('me-premium'));
      expect(find.text('Save 72%'), findsOneWidget);
      expect(find.text('₹8 a month'), findsOneWidget);
    },
  );

  testWidgets(
    'opening the page hands over a purchase the server never heard about',
    (tester) async {
      final store = FakeGoogleStore()..leftovers = ['left-over-token-1234'];
      final api = FakeApi()
        ..plansResult = plans
        ..sub = const Subscription(premium: false, provider: 'google');
      await pumpApp(
        tester,
        api: api,
        overrides: [storeProvider('google').overrideWithValue(store)],
      );
      await tester.tap(k('tab-4'));
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('me-premium'));
      await tester.pumpAndSettle();
      expect(api.bought, ['left-over-token-1234']);
      expect(store.finished, ['left-over-token-1234']);
      expect(k('premium-status'), findsOneWidget);
    },
  );

  testWidgets('a purchase Google was not told about is finished when the app opens again, once, for the same person', (tester) async {
    for (final (owner, tries) in [(readyUser.id, 1), ('someone-else', 0)]) {
      final store = FakeGoogleStore()..leftovers = ['paid-token-1234'];
      final api = FakeApi()
        ..plansResult = plans
        ..sub = const Subscription(premium: true, provider: 'google');
      await pumpApp(
        tester,
        api: api,
        prefs: {'purchase_unfinished': owner},
        overrides: [storeProvider('google').overrideWithValue(store)],
      );
      expect(store.finished, hasLength(tries));
      expect(api.paywallViews, 0);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(store.finished, hasLength(tries));
      await tester.pumpWidget(const SizedBox());
    }
  });
}
