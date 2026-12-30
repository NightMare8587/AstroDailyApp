import 'dart:convert';

import 'package:astrodaily/core/api/api_client.dart';
import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/billing/razorpay_store.dart';
import 'package:flutter_test/flutter_test.dart';

class _Api extends Fake implements ApiClient {
  bool? askedTrial;

  @override
  Future<({String keyId, String subscriptionId, String email})>
  razorpayCheckout(String productId, {required bool trial}) async {
    askedTrial = trial;
    return (
      keyId: 'rzp_test_x',
      subscriptionId: 'sub_1',
      email: 'a@example.com',
    );
  }
}

const _plan = Plan(id: 'monthly', periodDays: 30, priceInr: 49, trialDays: 1);

void main() {
  test(
    'checkout pays for the subscription the server made, and its proof goes back to the server',
    () async {
      final api = _Api();
      Map<String, Object>? options;
      final store = RazorpayStore(api, (o) async {
        options = o;
        return (paymentId: 'pay_1', signature: 'abc');
      });
      final token = await store.purchase(
        _plan,
        trial: true,
        confirm: () async => false,
      );
      expect(token, 'rzp:pay_1:abc:sub_1');
      expect(api.askedTrial, isTrue);
      expect(options!['subscription_id'], 'sub_1');
      expect(options!['key'], 'rzp_test_x');
      expect(jsonEncode(options), contains('a@example.com'));
    },
  );

  test('closing checkout buys nothing', () async {
    final store = RazorpayStore(_Api(), (_) async => null);
    expect(
      await store.purchase(_plan, trial: true, confirm: () async => true),
      isNull,
    );
  });
}
