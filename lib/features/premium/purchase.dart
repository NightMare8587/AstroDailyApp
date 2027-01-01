import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics.dart';
import '../../core/api/billing.dart';
import '../../core/app_moments/app_moments.dart';
import '../../core/billing/razorpay_store.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/auth.dart';
import '../../core/state/billing.dart';
import '../../core/state/providers.dart';
import '../../core/toast.dart';
import 'paywall_price.dart';

String planName(Strings s, String id) => id == 'monthly' ? s.planMonthly : s.planYearly;

/// The one way anything is bought, for every paywall: opens the store, hands the purchase to the server and says how it
/// went. True when Premium is bought, or turns out to be paid for already; a closed payment sheet is quiet. [extra] goes with the analytics events.
Future<bool> purchasePlan(
  BuildContext context,
  WidgetRef ref, {
  required Plans plans,
  required Plan plan,
  required PaywallPrice price,
  required bool trial,
  required String source,
  Map<String, Object> extra = const {},
  void Function(String)? onError,
  int? shownTrialDays,
}) async {
  final store = ref.read(storeProvider(plans.provider));
  if (store == null) return false;
  final s = ref.read(settingsProvider).s;
  final toaster = ref.read(toasterProvider);
  final analytics = ref.read(analyticsProvider);
  final params = {'plan': plan.id, 'source': source, ...extra};
  analytics.event(AnalyticsEvent.paywallButton, {'source': source});
  analytics.event(AnalyticsEvent.purchaseStarted, params);
  void playResult(String result) {
    if (plans.provider == 'google') {
      analytics.event(AnalyticsEvent.playSheet, {'source': source, 'result': result});
    }
  }
  final updates = ref.read(appMomentsProvider.notifier)..purchaseStarted(); // no hard update over a payment
  try {
    final result = await ref
        .read(subscriptionProvider.notifier)
        .buy(
          plan,
          store,
          trial: trial,
          provider: plans.provider,
          amount: price.amount,
          currency: price.currency,
          formattedPrice: price.text,
          shownPrice: price.shownPrice,
          shownTrialDays: shownTrialDays,
          params: params,
          confirm: () async {
            if (plans.provider != 'fake' || !context.mounted) return false;
            return await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    key: const ValueKey('test-store'),
                    title: Text(s.testStoreTitle),
                    content: Text(s.testStoreBody(price.text, planName(s, plan.id))),
                    actions: [
                      TextButton(
                        key: const ValueKey('test-store-no'),
                        onPressed: () => Navigator.pop(ctx, false),
                        child: Text(s.notNow),
                      ),
                      TextButton(
                        key: const ValueKey('test-store-yes'),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text(s.buy),
                      ),
                    ],
                  ),
                ) ??
                false;
          },
        );
    if (result == BuyResult.cancelled) {
      playResult('cancelled');
      analytics.event(AnalyticsEvent.purchaseCancelled, params);
      return false;
    }
    if (result == BuyResult.bought) playResult('started');
    toaster.success(s.premiumActive);
    // The trial or purchase events are sent by [SubscriptionController], which also sees the ones that finish later.
    return true;
  } catch (e) {
    playResult('failed');
    final message = e is RazorpayPaymentRefused ? s.paymentRefused : s.purchaseFailed;
    if (onError != null) {
      onError(message);
    } else {
      toaster.error(message, key: const ValueKey('purchase-failed'));
    }
    if (context.mounted && (trial || plans.provider == 'google')) ref.invalidate(storeOffersProvider(plans.provider));
    analytics.event(AnalyticsEvent.purchaseFailed, params);
    return false;
  } finally {
    updates.purchaseEnded();
  }
}

/// Tells the server the paywall was seen, and hands it any purchase it may never have heard about (the app closed
/// right after paying). Quiet: neither may interrupt the paywall.
Future<void> paywallOpened(WidgetRef ref, {bool reportSeen = true}) async {
  if (reportSeen && ref.read(authProvider).signedIn) ref.read(apiClientProvider).paywallSeen().ignore();
  await _recover(ref, () => ref.read(plansProvider.future));
}

/// Only the second half of [paywallOpened], for when no paywall is on screen: a locked account that opens the app, or
/// a purchase that was not finished last time ([evenIfPremium]).
Future<void> recoverPurchases(WidgetRef ref, {bool evenIfPremium = false}) =>
    _recover(ref, ref.read(apiClientProvider).plans, evenIfPremium: evenIfPremium);

Future<void> _recover(WidgetRef ref, Future<Plans> Function() load, {bool evenIfPremium = false}) async {
  try {
    final plans = await load();
    if (!ref.context.mounted) return;
    // With Razorpay on sale, a purchase made on Play before the switch must still reach the server.
    if (plans.provider != 'google' && plans.provider != 'razorpay') return;
    final stores = [ref.read(storeProvider('google')), if (plans.provider == 'razorpay') ref.read(storeProvider('razorpay'))].nonNulls.toList();
    if (!evenIfPremium && (ref.read(subscriptionProvider).value?.premium ?? false)) return;
    await ref.read(subscriptionProvider.notifier).recover(stores);
  } catch (_) {}
}
