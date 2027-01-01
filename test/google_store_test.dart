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
  bool trialAvailable = false;
  bool yearlyTrialAvailable = false;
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
        PricingPhaseWrapper(billingCycleCount: 0, billingPeriod: 'P1M', formattedPrice: price, priceAmountMicros: (double.parse(price.substring(1)) * 1000000).round(), priceCurrencyCode: 'INR', recurrenceMode: RecurrenceMode.infiniteRecurring);
    SubscriptionOfferDetailsWrapper offer(String plan, String price, {String? offerId, String? freePeriod}) =>
        SubscriptionOfferDetailsWrapper(basePlanId: plan, offerId: offerId, offerTags: const [], offerIdToken: 'token-$plan${offerId ?? ''}', pricingPhases: [
          if (freePeriod != null)
            PricingPhaseWrapper(billingCycleCount: 1, billingPeriod: freePeriod, formattedPrice: 'Free', priceAmountMicros: 0, priceCurrencyCode: 'INR', recurrenceMode: RecurrenceMode.finiteRecurring),
          phase(price),
        ]);
    final wrapper = ProductDetailsWrapper(
      description: 'd',
      name: 'Premium',
      productId: 'premium',
      productType: ProductType.subs,
      title: 'Premium',
      subscriptionOfferDetails: [
        offer('monthly', '₹29.00', offerId: 'discount'),
        offer('monthly', '₹49.00'),
        offer('yearly', '₹399.00'),
        if (trialAvailable) offer('monthly', '₹59.00', offerId: 'trial', freePeriod: 'P2W'),
        if (yearlyTrialAvailable) offer('yearly', '₹699.00', offerId: 'trial', freePeriod: 'P2W'),
      ],
    );
    return ProductDetailsResponse(productDetails: GooglePlayProductDetails.fromProductDetails(wrapper), notFoundIDs: const []);
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    boughtWithOfferToken = (purchaseParam as GooglePlayPurchaseParam).offerToken;
    scheduleMicrotask(() => events.add(onBuy));
    return startsCheckout;
  }

  bool startsCheckout = true;

  @override
  Future<void> restorePurchases({String? applicationUserName}) async => scheduleMicrotask(() => events.add(onRestore));

  @override
  Future<void> completePurchase(PurchaseDetails purchase) => _complete(purchase); // like the plugin: the result is hidden in a Future<void>
  Future<BillingResultWrapper> _complete(PurchaseDetails purchase) async {
    completed.add(purchase.verificationData.serverVerificationData);
    return BillingResultWrapper(responseCode: completeCode);
  }

  BillingResponse completeCode = BillingResponse.ok;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

PurchaseDetails purchase(PurchaseStatus status, {String token = 'play-token-123456', String productId = 'premium'}) => PurchaseDetails(
      productID: productId,
      verificationData: PurchaseVerificationData(localVerificationData: '', serverVerificationData: token, source: 'google_play'),
      transactionDate: '1',
      status: status,
    )..pendingCompletePurchase = true;

void main() {
  const monthly = Plan(id: 'monthly', periodDays: 30, priceInr: 49, trialDays: 7);
  Future<bool> yes() async => true;
  Map<String, (String, double?, String?, int?)> details(Map<String, StoreOffer> offers) =>
      offers.map((id, o) => MapEntry(id, (o.price, o.amount, o.currencyCode, o.trialDays)));


  test('the prices are the store\'s own, for the plain plans (not a special offer)', () async {
    expect(details(await GooglePlayStore(FakeIap()).offers()), {
      'monthly': ('₹49.00', 49.0, 'INR', null),
      'yearly': ('₹399.00', 399.0, 'INR', null),
    });
  });

  test('without Google Play there are no prices and a purchase fails', () async {
    final iap = FakeIap()..available = false;
    expect(await GooglePlayStore(iap).offers(), isEmpty);
    expect(GooglePlayStore(iap).purchase(monthly, trial: false, confirm: yes), throwsStateError);
  });

  test('the free phase wins for its base plan, and buying uses its offer token', () async {
    final iap = FakeIap()
      ..trialAvailable = true
      ..onBuy = [purchase(PurchaseStatus.purchased)];
    final store = GooglePlayStore(iap);
    expect(details(await store.offers()), {
      'monthly': ('₹59.00', 59.0, 'INR', 14),
      'yearly': ('₹399.00', 399.0, 'INR', null),
    });
    expect(await store.purchase(monthly, trial: true, confirm: yes), 'play-token-123456');
    expect(iap.boughtWithOfferToken, 'token-monthlytrial');

    iap.trialAvailable = false;
    iap.boughtWithOfferToken = null;
    await expectLater(store.purchase(monthly, trial: true, confirm: yes), throwsStateError);
    expect(iap.boughtWithOfferToken, isNull);
  });

  test('a yearly trial is never offered; the normal yearly offer stays at its full price', () async {
    const yearly = Plan(id: 'yearly', periodDays: 365, priceInr: 399, trialDays: 7);
    final iap = FakeIap()
      ..trialAvailable = true
      ..yearlyTrialAvailable = true
      ..onBuy = [purchase(PurchaseStatus.purchased)];
    final store = GooglePlayStore(iap);
    expect(details(await store.offers()), {
      'monthly': ('₹59.00', 59.0, 'INR', 14),
      'yearly': ('₹399.00', 399.0, 'INR', null),
    });
    await expectLater(store.purchase(yearly, trial: true, confirm: yes), throwsStateError);
    expect(iap.boughtWithOfferToken, isNull);
    expect(await store.purchase(yearly, trial: false, confirm: yes), 'play-token-123456');
    expect(iap.boughtWithOfferToken, 'token-yearly');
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

  test('Google refusing to finish a purchase is a failure, and it can be finished later', () async {
    final iap = FakeIap()
      ..onBuy = [purchase(PurchaseStatus.purchased)]
      ..onRestore = [purchase(PurchaseStatus.restored)]
      ..completeCode = BillingResponse.serviceUnavailable;
    final store = GooglePlayStore(iap, const Duration(milliseconds: 20));
    final token = (await store.purchase(monthly, trial: false, confirm: yes))!;
    await expectLater(store.complete(token), throwsStateError);
    iap.completeCode = BillingResponse.ok;
    expect(await store.unfinished(), [token]);
    await store.complete(token);
    expect(iap.completed, hasLength(2));
  });

  test('backing out gives null, a failure throws, a pending payment waits for the result', () async {
    var iap = FakeIap()..onBuy = [purchase(PurchaseStatus.canceled, productId: '')];
    expect(await GooglePlayStore(iap).purchase(monthly, trial: false, confirm: yes), isNull);

    iap = FakeIap()..onBuy = [PurchaseDetails(productID: 'premium', verificationData: PurchaseVerificationData(localVerificationData: '', serverVerificationData: '', source: ''), transactionDate: '1', status: PurchaseStatus.error)..error = IAPError(source: 'google_play', code: 'x', message: 'failed')];
    expect(GooglePlayStore(iap).purchase(monthly, trial: false, confirm: yes), throwsA(isA<IAPError>()));

    iap = FakeIap()..startsCheckout = false;
    await expectLater(GooglePlayStore(iap).purchase(monthly, trial: false, confirm: yes), throwsStateError);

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
