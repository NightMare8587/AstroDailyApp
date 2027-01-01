import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import '../api/billing.dart';

class StoreOffer {
  const StoreOffer({
    required this.price,
    this.trialDays,
    this.amount,
    this.amountMicros,
    this.currencyCode,
    this.trialPrice,
  });

  final String price;
  final int? trialDays;
  final double? amount;
  final int? amountMicros;
  final String? currencyCode;
  final String? trialPrice; // what the trial costs, e.g. "₹1"; null: the trial is free
}

/// Where a purchase is made. Google Play is the real one; the fake store stands in for testing. It hands back the
/// purchase token that the server then checks with the store.
abstract class Store {
  /// Starts a purchase of [plan]. Returns the purchase token, or null if the person backed out.
  Future<String?> purchase(Plan plan, {required bool trial, required Future<bool> Function() confirm});

  /// Tells the store the server has accepted [token]. Google refunds a purchase that is never finished.
  Future<void> complete(String token);

  /// Purchases the store has but the server may not know about (the app was closed or offline right after paying).
  Future<List<String>> unfinished();

  /// The store's price and any eligible trial, by plan id.
  Future<Map<String, StoreOffer>> offers();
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
  Future<Map<String, StoreOffer>> offers() async => const {};
}

/// Google Play. One subscription, `premium`, with two base plans whose ids are the plan ids (`monthly`, `yearly`).
class GooglePlayStore implements Store {
  GooglePlayStore([InAppPurchase? iap, this.settle = const Duration(seconds: 2)]) : _iap = iap ?? InAppPurchase.instance;
  final InAppPurchase _iap;
  final Duration settle; // how long to wait for restored purchases to arrive on the stream
  static const productId = 'premium';
  final _bought = <String, PurchaseDetails>{}; // token -> the purchase, until the server has accepted it

  Future<Map<String, ({GooglePlayProductDetails details, StoreOffer offer})>> _offers({required bool includeTrials}) async {
    if (!await _iap.isAvailable()) return {};
    final r = await _iap.queryProductDetails({productId});
    final out = <String, ({GooglePlayProductDetails details, StoreOffer offer})>{};
    for (final d in r.productDetails) {
      if (d is! GooglePlayProductDetails || d.id != productId) continue;
      final index = d.subscriptionIndex;
      if (index == null) continue;
      final details = d.productDetails.subscriptionOfferDetails?[index];
      if (details == null) continue;
      final id = details.basePlanId;
      if (details.offerId == null) {
        out.putIfAbsent(
          id,
          () => (
            details: d,
            offer: StoreOffer(
              price: d.price, amount: d.rawPrice, currencyCode: d.currencyCode,
              amountMicros: details.pricingPhases.firstOrNull?.priceAmountMicros,
            ),
          ),
        );
      } else if (includeTrials && out[id]?.offer.trialDays == null) {
        if (id != 'monthly') continue;
        final phases = details.pricingPhases;
        if (phases.length != 2 || phases.first.priceAmountMicros != 0) continue;
        final paid = phases.last;
        if (paid.priceAmountMicros <= 0 || paid.recurrenceMode != RecurrenceMode.infiniteRecurring ||
            paid.billingPeriod != 'P1M') {
          continue;
        }
        final period = RegExp(r'^P(\d+)([DW])$').firstMatch(phases.first.billingPeriod);
        final units = int.tryParse(period?.group(1) ?? '') ?? 0;
        if (units <= 0) continue;
        final days = units * (period?.group(2) == 'W' ? 7 : 1);
        out[id] = (
          details: d,
          offer: StoreOffer(
            price: paid.formattedPrice,
            trialDays: days,
            amount: paid.priceAmountMicros / 1000000,
            amountMicros: paid.priceAmountMicros,
            currencyCode: paid.priceCurrencyCode,
          ),
        );
      }
    }
    return out;
  }

  @override
  Future<Map<String, StoreOffer>> offers() async =>
      (await _offers(includeTrials: true)).map((id, entry) => MapEntry(id, entry.offer));

  @override
  Future<String?> purchase(Plan plan, {
    required bool trial, required Future<bool> Function() confirm,
    RenewalPrice? shownPrice, int? shownTrialDays,
  }) async {
    final selected = (await _offers(includeTrials: trial))[plan.id];
    final offerToken = selected?.details.offerToken;
    if (selected == null || offerToken == null || (trial && selected.offer.trialDays == null)) {
      throw StateError('Google Play does not offer this plan');
    }
    if (shownPrice != null && (selected.offer.amountMicros != shownPrice.amountMicros ||
        selected.offer.currencyCode != shownPrice.currency) ||
        shownTrialDays != null && selected.offer.trialDays != shownTrialDays) {
      throw StateError('Google Play changed the offer');
    }
    final done = Completer<String?>();
    late final StreamSubscription<List<PurchaseDetails>> sub;
    sub = _iap.purchaseStream.listen((events) {
      for (final p in events) {
        if (done.isCompleted) break;
        // Play sends a synthetic result with no product ID when nothing was bought.
        final checkoutResult = p.productID.isEmpty &&
            (p.status == PurchaseStatus.canceled || p.status == PurchaseStatus.error);
        if (p.productID != productId && !checkoutResult) continue;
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
      final started = await _iap.buyNonConsumable(purchaseParam: GooglePlayPurchaseParam(productDetails: selected.details, offerToken: offerToken));
      if (!started && !done.isCompleted) throw StateError('Google Play could not open checkout');
      return await done.future;
    } finally {
      await sub.cancel();
    }
  }

  @override
  Future<void> complete(String token) async {
    final p = _bought.remove(token);
    if (p == null || !p.pendingCompletePurchase) return;
    // Google answers with a result code, which the plugin's shared interface hides: a refusal does not throw.
    final Object? result = await (_iap.completePurchase(p) as Future<Object?>);
    if (result is BillingResultWrapper && result.responseCode != BillingResponse.ok) {
      throw StateError('Google Play did not finish the purchase: ${result.responseCode}');
    }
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
