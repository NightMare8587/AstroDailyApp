import 'dart:async';

import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../api/billing.dart';
import 'store.dart';

/// What Razorpay's checkout hands back after a payment.
typedef RazorpayPaid = ({String paymentId, String signature});

/// An attempt to pay was refused and no payment was made, so it is safe to suggest another try.
class RazorpayPaymentRefused implements Exception {
  const RazorpayPaymentRefused();
}

/// Reasons from Razorpay that say the payment was refused. Technical errors, timeouts and pending payments are left out:
/// the money may still have moved.
const _refusals = {
  'payment_failed',
  'payment_declined',
  'payment_risk_check_failed',
  'declined_by_bank',
  'insufficient_funds',
  'insufficient_balance',
  'incorrect_pin',
  'pin_attempts_exceeded',
  'transaction_limit_exceeded',
  'transaction_amount_limit_exceeded',
  'transaction_daily_limit_exceeded',
  'transaction_daily_count_exceeded',
};

/// Only Razorpay's own error about a payment it had started counts. A checkout that is simply closed has the reason
/// `payment_cancelled`, and so has one closed while the UPI app's answer is still on its way.
bool _refused(PaymentFailureResponse r) {
  final error = r.error, metadata = error?['metadata'];
  final id = metadata is Map ? metadata['payment_id'] : null;
  return id is String && id.startsWith('pay_') && error?['action'] != 'PENDING' && _refusals.contains(error?['reason']);
}

/// Shows Razorpay's checkout. Null when the person closed it; throws when the payment failed, [RazorpayPaymentRefused]
/// if it was certainly refused.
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
      if (_refused(r)) {
        done.completeError(const RazorpayPaymentRefused());
      } else if (r.code == Razorpay.PAYMENT_CANCELLED) {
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
