import 'package:astrodaily/core/api/api_client.dart';
import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/billing/razorpay_store.dart';
import 'package:astrodaily/core/billing/store.dart';
import 'package:astrodaily/core/state/billing.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:astrodaily/features/decision/hard_paywall_page.dart';
import 'package:astrodaily/features/premium/paywall_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

class _Checkout extends Fake implements ApiClient {
  @override
  Future<({String keyId, String subscriptionId, String email})> razorpayCheckout(String productId, {required bool trial}) async =>
      (keyId: 'rzp_test_x', subscriptionId: 'sub_1', email: 'a@example.com');
}

/// The real store and the real plugin; only the prices are made up, and the phone's side answers with [_answer].
class _Store extends RazorpayStore {
  _Store(SharedPreferences prefs) : super(_Checkout(), prefs);
  @override
  Future<Map<String, StoreOffer>> offers() async => const {
        'monthly': StoreOffer(price: '₹49', amount: 49, currencyCode: 'INR', trialDays: 1, trialPrice: '₹1'),
        'yearly': StoreOffer(price: '₹399', amount: 399, currencyCode: 'INR'),
      };
}

/// What the plugin's Android side sends for a checkout that ended without a payment.
Map<String, Object?> _ended(String reason, {int code = 2, String? paymentId, String? action}) => {
      'type': 1,
      'data': {
        'code': code,
        'message': 'x',
        'responseBody': {
          'code': 'BAD_REQUEST_ERROR',
          'step': 'payment_authentication',
          'reason': reason,
          'action': ?action,
          'metadata': {'payment_id': ?paymentId},
        },
      },
    };

const _refused = {
  'en': "The payment didn't go through. Try again with another UPI app, like Paytm or PhonePe.",
  'hi': 'पेमेंट नहीं हो पाया। किसी दूसरे UPI ऐप से फिर कोशिश करें, जैसे Paytm या PhonePe।',
};
const _general = {
  'en': 'The purchase could not be completed. Please try again.',
  'hi': 'खरीदारी पूरी नहीं हो सकी। कृपया फिर कोशिश करें।',
};

void main() {
  final toast = find.byKey(const ValueKey('purchase-failed'));
  final paywalls = <(String, Widget, ValueKey<String>)>[
    ('regular', const PaywallPage(source: 'test'), const ValueKey('buy')),
    ('hard', const HardPaywallPage(choice: 'job'), const ValueKey('hard-buy')),
  ];

  void answer(WidgetTester tester, Map<String, Object?> result) {
    const channel = MethodChannel('razorpay_flutter');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async => call.method == 'open' ? result : null);
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
  }

  Future<void> pay(WidgetTester tester, Widget page, ValueKey<String> button, String lang, {bool serverDown = false}) async {
    final api = FakeApi()
      ..sub = const Subscription(premium: false, provider: 'razorpay')
      ..buyFails = serverDown
      ..plansResult = const Plans(provider: 'razorpay', plans: [
        Plan(id: 'monthly', periodDays: 30, priceInr: 49, trialDays: 1),
        Plan(id: 'yearly', periodDays: 365, priceInr: 399, trialDays: 0),
      ]);
    await pumpApp(tester, api: api, prefs: {'rashi': 4, 'lang': lang}, overrides: [
      storeProvider('google').overrideWithValue(null),
      storeProvider('razorpay').overrideWith((ref) => _Store(ref.watch(sharedPreferencesProvider))),
    ]);
    tester.state<NavigatorState>(find.byType(Navigator).first).pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => page), (_) => false);
    await tester.pumpAndSettle();
    await tapKey(tester, button);
  }

  for (final (name, page, button) in paywalls) {
    for (final lang in ['en', 'hi']) {
      testWidgets('$name paywall, $lang: a refused payment suggests another UPI app', (tester) async {
        answer(tester, _ended('payment_failed', paymentId: 'pay_1'));
        await pay(tester, page, button, lang);
        expect(toast, findsOneWidget);
        expect(find.text(_refused[lang]!), findsOneWidget);
      });

      testWidgets('$name paywall, $lang: closing the checkout says nothing', (tester) async {
        answer(tester, _ended('payment_cancelled'));
        await pay(tester, page, button, lang);
        expect(toast, findsNothing);
        expect(find.text(_refused[lang]!), findsNothing);
      });

      testWidgets('$name paywall, $lang: paid but not confirmed never says to pay again', (tester) async {
        answer(tester, {
          'type': 0,
          'data': {'razorpay_payment_id': 'pay_1', 'razorpay_signature': 'abc'},
        });
        await pay(tester, page, button, lang, serverDown: true);
        expect(find.text(_general[lang]!), findsOneWidget);
        expect(find.text(_refused[lang]!), findsNothing);
      });
    }
  }

  // What cannot be told apart from a payment that may still go through.
  for (final (name, result, message) in [
    ('closed while the UPI app had not answered', _ended('payment_cancelled', paymentId: 'pay_1'), null),
    ('a payment still waiting for approval', _ended('payment_pending_approval', paymentId: 'pay_1'), null),
    ('a failure marked as pending', _ended('payment_failed', paymentId: 'pay_1', action: 'PENDING'), null),
    ('a technical error at the bank', _ended('bank_technical_error', paymentId: 'pay_1'), null),
    ('a failure before any payment was started', _ended('payment_failed'), null),
    ('a checkout that did not load', _ended('payment_error', code: 0), _general['en']),
  ]) {
    testWidgets('$name keeps what is said today', (tester) async {
      answer(tester, result);
      await pay(tester, paywalls.first.$2, paywalls.first.$3, 'en');
      expect(find.text(_refused['en']!), findsNothing);
      expect(toast, message == null ? findsNothing : findsOneWidget);
      if (message != null) expect(find.text(message), findsOneWidget);
    });
  }
}
