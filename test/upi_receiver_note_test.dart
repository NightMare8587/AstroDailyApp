import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/billing/store.dart';
import 'package:astrodaily/core/state/billing.dart';
import 'package:astrodaily/features/decision/hard_paywall_page.dart';
import 'package:astrodaily/features/premium/paywall_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

class _Store implements Store {
  @override
  Future<Map<String, StoreOffer>> offers() async => const {
        'monthly': StoreOffer(price: '₹49', amount: 49, currencyCode: 'INR', trialDays: 1, trialPrice: '₹1'),
        'yearly': StoreOffer(price: '₹399', amount: 399, currencyCode: 'INR'),
      };
  @override
  Future<String?> purchase(Plan plan, {required bool trial, required Future<bool> Function() confirm}) async => null;
  @override
  Future<void> complete(String token) async {}
  @override
  Future<List<String>> unfinished() async => const [];
}

const _texts = {
  'en': 'Your UPI app will show Pulkit Loya, the maker of AstroDaily.',
  'hi': 'आपके UPI ऐप में Pulkit Loya नाम दिखेगा, जिन्होंने AstroDaily बनाया है।',
};
final _note = find.byKey(const ValueKey('upi-receiver'));

void main() {
  final paywalls = <(String, Widget, ValueKey<String>)>[
    ('regular', const PaywallPage(source: 'test'), const ValueKey('buy')),
    ('hard', const HardPaywallPage(choice: 'job'), const ValueKey('hard-buy')),
  ];

  Future<void> open(WidgetTester tester, Widget page, String provider, {String lang = 'en', Size? size, double text = 1, bool premium = false}) async {
    await tester.pumpWidget(const SizedBox()); // a test may open it twice
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    final api = FakeApi()
      ..sub = Subscription(premium: premium, plan: premium ? 'monthly' : null, provider: provider, source: premium ? provider : null)
      ..plansResult = Plans(provider: provider, plans: const [
        Plan(id: 'monthly', periodDays: 30, priceInr: 49, trialDays: 1),
        Plan(id: 'yearly', periodDays: 365, priceInr: 399, trialDays: 0),
      ]);
    await pumpApp(tester, api: api, prefs: {'rashi': 4, 'lang': lang}, overrides: [storeProvider(provider).overrideWithValue(_Store())]);
    // Without the Shell underneath, which has its own trouble with a small screen.
    tester.state<NavigatorState>(find.byType(Navigator).first).pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => page), (_) => false);
    await tester.pumpAndSettle();
    if (size != null) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
    }
  }

  for (final (name, page, button) in paywalls) {
    for (final lang in ['en', 'hi']) {
      testWidgets('$name paywall, $lang: the name is right above the pay button', (tester) async {
        await open(tester, page, 'razorpay', lang: lang);
        expect(find.text(_texts[lang]!), findsOneWidget);
        final gap = tester.getTopLeft(find.byKey(button)).dy - tester.getBottomLeft(_note).dy;
        expect(gap, inInclusiveRange(0, 12));
      });
    }

    for (final provider in ['google', 'fake', 'none']) {
      testWidgets('$name paywall: nothing with provider $provider', (tester) async {
        await open(tester, page, provider);
        expect(find.byKey(button), findsOneWidget);
        expect(_note, findsNothing);
      });
    }

    for (final (size, text) in [(const Size(320, 568), 1.0), (const Size(360, 640), 1.0), (const Size(360, 640), 1.3), (const Size(320, 640), 1.3), (const Size(360, 740), 1.6), (const Size(393, 851), 2.0), (const Size(320, 568), 1.6)]) {
      testWidgets('$name paywall, Hindi, ${size.width}x${size.height}, text $text: no less of the pay button shows than before', (tester) async {
        await open(tester, page, 'google', lang: 'hi', size: size, text: text);
        final before = tester.getRect(find.byKey(button)).bottom;
        await open(tester, page, 'razorpay', lang: 'hi', size: size, text: text);
        final after = tester.getRect(find.byKey(button)).bottom;
        expect(tester.takeException(), isNull);
        expect(_note, findsOneWidget);
        if (before <= size.height) expect(after, lessThanOrEqualTo(size.height));
      });
    }
  }

  testWidgets('not shown to someone who is Premium', (tester) async {
    await open(tester, const PaywallPage(source: 'test'), 'razorpay', premium: true);
    expect(find.byKey(const ValueKey('paywall-title')), findsOneWidget);
    expect(find.byKey(const ValueKey('buy')), findsNothing);
    expect(_note, findsNothing);
  });
}
