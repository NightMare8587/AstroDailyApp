import 'dart:async';

import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../api/billing.dart';
import 'store.dart';

/// What Razorpay's checkout hands back after a payment.
typedef RazorpayPaid = ({String paymentId, String signature});

/// Shows Razorpay's checkout. Null when the person closed it; throws when the payment failed.
typedef RazorpayCheckout =
    Future<RazorpayPaid?> Function(Map<String, Object> options);

Future<RazorpayPaid?> openRazorpayCheckout(Map<String, Object> options) async {
  final razorpay = Razorpay();
  final done = Completer<RazorpayPaid?>();
  razorpay
    ..on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse r) {
      final id = r.paymentId, signature = r.signature;
      if (done.isCompleted) return;
      if (id == null || signature == null) {
        done.completeError(StateError('Razorpay sent no proof of payment'));
      } else {
        done.complete((paymentId: id, signature: signature));
      }
    })
    ..on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse r) {
      if (done.isCompleted) return;
      if (r.code == Razorpay.PAYMENT_CANCELLED) {
        done.complete(null);
      } else {
        done.completeError(StateError('Razorpay payment failed: ${r.code}'));
      }
    });
  try {
    razorpay.open(options);
    return await done.future;
  } finally {
    razorpay.clear();
  }
}

/// Razorpay auto-pay. The server creates the subscription and says what is on offer; checkout only takes the payment,
/// and the server checks the result. The proof of payment is kept on the phone until the server has it: Razorpay tells
/// the server itself too, but that can be late.
class RazorpayStore implements Store {
  RazorpayStore(this._api, this._prefs, [this._checkout = openRazorpayCheckout]);

  final ApiClient _api;
  final SharedPreferences _prefs;
  final RazorpayCheckout _checkout;

  static const _unsentKey = 'razorpay_unsent';

  @override
  Future<Map<String, StoreOffer>> offers() => _api.razorpayOffers();

  @override
  Future<String?> purchase(
    Plan plan, {
    required bool trial,
    required Future<bool> Function() confirm,
  }) async {
    final order = await _api.razorpayCheckout(plan.id, trial: trial);
    final paid = await _checkout({
      'key': order.keyId,
      'subscription_id': order.subscriptionId,
      'name': 'AstroDaily',
      'description': 'Premium',
      'prefill': {'email': order.email},
      'theme': {'color': '#6D4AFF'},
    });
    if (paid == null) return null;
    final token =
        'rzp:${paid.paymentId}:${paid.signature}:${order.subscriptionId}';
    await _prefs.setString(_unsentKey, token);
    return token;
  }

  @override
  Future<void> complete(String token) async {
    if (_prefs.getString(_unsentKey) == token) await _prefs.remove(_unsentKey);
  }

  @override
  Future<List<String>> unfinished() async => [?_prefs.getString(_unsentKey)];
}
