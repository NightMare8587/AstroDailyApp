import 'dart:async';

import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/billing/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

/// The parts of Google's billing client the store uses.
class FakeIap implements InAppPurchase {
  final events = StreamController<List<PurchaseDetails>>.broadcast();
  final completed = <String>[];
  bool available = true;
  String? boughtWithOfferToken;
  List<PurchaseDetails> onBuy = const [];
  List<PurchaseDetails> onRestore = const [];

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => events.stream;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> identifiers) async {
    PricingPhaseWrapper phase(String price) =>
        PricingPhaseWrapper(billingCycleCount: 0, billingPeriod: 'P1M', formattedPrice: price, priceAmountMicros: 1, priceCurrencyCode: 'INR', recurrenceMode: RecurrenceMode.infiniteRecurring);
    SubscriptionOfferDetailsWrapper offer(String plan, String price, {String? offerId}) =>
        SubscriptionOfferDetailsWrapper(basePlanId: plan, offerId: offerId, offerTags: const [], offerIdToken: 'token-$plan${offerId ?? ''}', pricingPhases: [phase(price)]);
    final wrapper = ProductDetailsWrapper(
      description: 'd',
      name: 'Premium',
      productId: 'premium',
      productType: ProductType.subs,
      title: 'Premium',
      subscriptionOfferDetails: [
        offer('monthly', '₹49.00', offerId: 'trial'), // a special offer: not the plain plan
        offer('monthly', '₹49.00'),
        offer('yearly', '₹399.00'),
      ],
    );
    return ProductDetailsResponse(productDetails: GooglePlayProductDetails.fromProductDetails(wrapper), notFoundIDs: const []);
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    boughtWithOfferToken = (purchaseParam as GooglePlayPurchaseParam).offerToken;
    scheduleMicrotask(() => events.add(onBuy));
    return true;
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) async => scheduleMicrotask(() => events.add(onRestore));

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async => completed.add(purchase.verificationData.serverVerificationData);

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

PurchaseDetails purchase(PurchaseStatus status, {String token = 'play-token-123456'}) => PurchaseDetails(
      productID: 'premium',
      verificationData: PurchaseVerificationData(localVerificationData: '', serverVerificationData: token, source: 'google_play'),
      transactionDate: '1',
      status: status,
    )..pendingCompletePurchase = true;

void main() {
  const monthly = Plan(id: 'monthly', periodDays: 30, priceInr: 49, trialDays: 7);
  Future<bool> yes() async => true;

  test('the prices are the store\'s own, for the plain plans (not a special offer)', () async {
    expect(await GooglePlayStore(FakeIap()).prices(), {'monthly': '₹49.00', 'yearly': '₹399.00'});
  });

  test('without Google Play there are no prices and a purchase fails', () async {
    final iap = FakeIap()..available = false;
    expect(await GooglePlayStore(iap).prices(), isEmpty);
    expect(GooglePlayStore(iap).purchase(monthly, trial: false, confirm: yes), throwsStateError);
  });

  test('buying starts the plain monthly offer and returns the purchase token; completing tells Google', () async {
    final iap = FakeIap()..onBuy = [purchase(PurchaseStatus.purchased)];
    final store = GooglePlayStore(iap);
    expect(await store.purchase(monthly, trial: false, confirm: yes), 'play-token-123456');
    expect(iap.boughtWithOfferToken, 'token-monthly');
    await store.complete('play-token-123456');
    expect(iap.completed, ['play-token-123456']);
    await store.complete('play-token-123456'); // only once
    expect(iap.completed, hasLength(1));
  });

  test('backing out gives null, a failure throws, a pending payment waits for the result', () async {
    var iap = FakeIap()..onBuy = [purchase(PurchaseStatus.canceled)];
    expect(await GooglePlayStore(iap).purchase(monthly, trial: false, confirm: yes), isNull);

    iap = FakeIap()..onBuy = [PurchaseDetails(productID: 'premium', verificationData: PurchaseVerificationData(localVerificationData: '', serverVerificationData: '', source: ''), transactionDate: '1', status: PurchaseStatus.error)..error = IAPError(source: 'google_play', code: 'x', message: 'failed')];
    expect(GooglePlayStore(iap).purchase(monthly, trial: false, confirm: yes), throwsA(isA<IAPError>()));

    iap = FakeIap()..onBuy = [purchase(PurchaseStatus.pending, token: ''), purchase(PurchaseStatus.purchased, token: 'later-token-123456')];
    expect(await GooglePlayStore(iap).purchase(monthly, trial: false, confirm: yes), 'later-token-123456');
  });

  test('purchases the server may not know about are found again', () async {
    final iap = FakeIap()..onRestore = [purchase(PurchaseStatus.restored, token: 'old-token-123456'), purchase(PurchaseStatus.canceled, token: 'other-token-1234')];
    final store = GooglePlayStore(iap, const Duration(milliseconds: 20));
    expect(await store.unfinished(), ['old-token-123456']);
    await store.complete('old-token-123456');
    expect(iap.completed, ['old-token-123456']);
  });
}
