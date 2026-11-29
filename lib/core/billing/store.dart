import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import '../api/billing.dart';

/// Where a purchase is made. Google Play is the real one; the fake store stands in for testing. It hands back the
/// purchase token that the server then checks with the store.
abstract class Store {
  /// Starts a purchase of [plan]. Returns the purchase token, or null if the person backed out.
  Future<String?> purchase(Plan plan, {required bool trial, required Future<bool> Function() confirm});

  /// Tells the store the server has accepted [token]. Google refunds a purchase that is never finished.
  Future<void> complete(String token);

  /// Purchases the store has but the server may not know about (the app was closed or offline right after paying).
  Future<List<String>> unfinished();

  /// The store's own price text for each plan ("₹49.00"), by plan id. Empty when the store has no say.
  Future<Map<String, String>> prices();
}

/// A test store. The server only accepts its tokens when it is itself in fake-store mode.
class FakeStore implements Store {
  @override
  Future<String?> purchase(Plan plan, {required bool trial, required Future<bool> Function() confirm}) async {
    if (!await confirm()) return null;
    return 'fake:${plan.id}:${trial ? 'trial' : 'paid'}:${DateTime.now().microsecondsSinceEpoch}';
  }

  @override
  Future<void> complete(String token) async {}

  @override
  Future<List<String>> unfinished() async => const [];

  @override
  Future<Map<String, String>> prices() async => const {};
}

/// Google Play. One subscription, `premium`, with two base plans whose ids are the plan ids (`monthly`, `yearly`).
class GooglePlayStore implements Store {
  GooglePlayStore([InAppPurchase? iap, this.settle = const Duration(seconds: 2)]) : _iap = iap ?? InAppPurchase.instance;
  final InAppPurchase _iap;
  final Duration settle; // how long to wait for restored purchases to arrive on the stream
  static const productId = 'premium';
  final _bought = <String, PurchaseDetails>{}; // token -> the purchase, until the server has accepted it

  /// The offer of the base plan [planId] that has no special offer on it (no trial or discount).
  Future<GooglePlayProductDetails?> _details(String planId) async {
    if (!await _iap.isAvailable()) return null;
    final r = await _iap.queryProductDetails({productId});
    for (final d in r.productDetails) {
      if (d is! GooglePlayProductDetails) continue;
      final offer = d.productDetails.subscriptionOfferDetails?[d.subscriptionIndex ?? 0];
      if (offer != null && offer.basePlanId == planId && offer.offerId == null) return d;
    }
    return null;
  }

  @override
  Future<Map<String, String>> prices() async {
    final out = <String, String>{};
    for (final id in const ['monthly', 'yearly']) {
      final d = await _details(id);
      if (d != null) out[id] = d.price;
    }
    return out;
  }

  @override
  Future<String?> purchase(Plan plan, {required bool trial, required Future<bool> Function() confirm}) async {
    final d = await _details(plan.id);
    if (d == null) throw StateError('Google Play does not offer this plan');
    final offerToken = d.productDetails.subscriptionOfferDetails![d.subscriptionIndex ?? 0].offerIdToken;
    final done = Completer<String?>();
    late final StreamSubscription<List<PurchaseDetails>> sub;
    sub = _iap.purchaseStream.listen((events) {
      for (final p in events) {
        if (p.productID != productId || done.isCompleted) continue;
        switch (p.status) {
          case PurchaseStatus.purchased:
          case PurchaseStatus.restored:
            _bought[p.verificationData.serverVerificationData] = p;
            done.complete(p.verificationData.serverVerificationData);
          case PurchaseStatus.canceled:
            done.complete(null);
          case PurchaseStatus.error:
            done.completeError(p.error ?? StateError('purchase failed'));
          case PurchaseStatus.pending:
            break; // Google is still taking the payment: wait
        }
      }
    });
    try {
      final started = await _iap.buyNonConsumable(purchaseParam: GooglePlayPurchaseParam(productDetails: d, offerToken: offerToken));
      if (!started) return null;
      return await done.future;
    } finally {
      await sub.cancel();
    }
  }

  @override
  Future<void> complete(String token) async {
    final p = _bought.remove(token);
    if (p != null && p.pendingCompletePurchase) await _iap.completePurchase(p);
  }

  @override
  Future<List<String>> unfinished() async {
    if (!await _iap.isAvailable()) return const [];
    final found = <String>[];
    final sub = _iap.purchaseStream.listen((events) {
      for (final p in events) {
        if (p.productID == productId && (p.status == PurchaseStatus.purchased || p.status == PurchaseStatus.restored)) {
          final token = p.verificationData.serverVerificationData;
          _bought[token] = p;
          found.add(token);
        }
      }
    });
    try {
      await _iap.restorePurchases();
      await Future<void>.delayed(settle); // the purchases arrive on the stream, not as the answer
    } finally {
      await sub.cancel();
    }
    return found;
  }
}
