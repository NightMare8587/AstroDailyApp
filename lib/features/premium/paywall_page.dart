import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/billing.dart';
import '../../core/state/billing.dart';
import '../../core/analytics/analytics.dart';
import '../../core/state/auth.dart';
import '../../core/state/phone_country.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../today/today_style.dart';
import 'cancel_autopay_button.dart';
import 'offer_paywall_page.dart';
import 'paywall_parts.dart';
import 'paywall_price.dart';
import 'price_shimmer.dart';
import 'purchase.dart';
import 'upi_receiver_note.dart';

/// What Premium adds, the two plans side by side, and the buy button. For someone who already has it: when it
/// renews or ends.
class PaywallPage extends ConsumerStatefulWidget {
  const PaywallPage({super.key, required this.source});

  final String source;

  static void open(BuildContext context, String source) {
    if (source == 'me') {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PaywallPage(source: source)));
    } else {
      unawaited(OfferPaywallPage.open(context, source));
    }
  }

  static void openLocked(
    BuildContext context,
    String feature, {
    String? source,
  }) {
    ProviderScope.containerOf(context, listen: false)
        .read(analyticsProvider)
        .event(AnalyticsEvent.lockTap, {'feature': feature});
    open(context, source ?? feature);
  }

  @override
  ConsumerState<PaywallPage> createState() => _PaywallPageState();
}

class _PaywallPageState extends ConsumerState<PaywallPage> {
  String _selected = 'yearly';
  late final Analytics _analytics;
  late final String _source;
  bool _bought = false;
  bool _closed = false;

  void _reportClose() {
    if (_closed && !_busy && !_bought) {
      _analytics.event(AnalyticsEvent.paywallClosed, {'source': _source});
    }
  }

  @override
  void initState() {
    super.initState();
    _analytics = ref.read(analyticsProvider);
    _source = widget.source;
    _analytics.event(AnalyticsEvent.paywallView, {'source': _source});
    // Behind the hard paywall a lock inside the app means the trial has just ended: back to the locked state.
    unawaited(ref.read(authProvider.notifier).refreshAccess());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(paywallOpened(ref));
    });
  }

  bool _busy = false;

  String _date(DateTime d, String lang) {
    try {
      return DateFormat('d MMM y', lang == 'hi' ? 'hi' : 'en').format(d);
    } catch (_) {
      return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    }
  }

  Future<void> _buy(Plans plans, Plan plan, PaywallPrice price, {required bool trial}) async {
    if (_busy) return;
    setState(() => _busy = true);
    _bought = await purchasePlan(context, ref, plans: plans, plan: plan, price: price, trial: trial, source: _source);
    _busy = false;
    if (mounted) setState(() {});
    _reportClose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final plans = ref.watch(plansProvider);
    final sub = ref.watch(subscriptionProvider).value ?? Subscription.free;

    Widget status() {
      final end = sub.expiresAt;
      final line = end == null
          ? ''
          : sub.trial
          ? (sub.source == 'razorpay' && sub.autoRenewing
                ? s.paidTrialRenews(_date(end, settings.lang))
                : sub.source == 'razorpay'
                ? s.premiumEnds(_date(end, settings.lang))
                : s.premiumTrialEnds(_date(end, settings.lang)))
          : sub.autoRenewing
          ? s.premiumRenews(_date(end, settings.lang))
          : s.premiumEnds(_date(end, settings.lang));
      return Container(
        key: const ValueKey('premium-status'),
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Night.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Night.teal.withValues(alpha: .5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.workspace_premium_rounded, color: Night.gold),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    s.youArePremium,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            if (sub.plan != null) ...[
              const SizedBox(height: 8),
              Text(
                planName(s, sub.plan!),
                style: const TextStyle(color: Night.muted, fontSize: 14),
              ),
            ],
            if (line.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                line,
                key: const ValueKey('premium-line'),
                style: const TextStyle(fontSize: 14),
              ),
            ],
            if (sub.source == 'razorpay' && sub.autoRenewing) ...[
              const SizedBox(height: 12),
              const CancelAutopayButton(),
            ],
            if (sub.provider == 'fake') ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  if (sub.autoRenewing)
                    OutlinedButton(
                      key: const ValueKey('test-cancel'),
                      onPressed: () =>
                          ref.read(subscriptionProvider.notifier).fakeCancel(),
                      child: Text(s.testCancel),
                    ),
                  OutlinedButton(
                    key: const ValueKey('test-end'),
                    onPressed: () =>
                        ref.read(subscriptionProvider.notifier).fakeExpire(),
                    child: Text(s.testEnd),
                  ),
                ],
              ),
            ],
          ],
        ),
      );
    }

    Widget? pinned; // the buy button stays on screen while the rest scrolls
    Widget buyArea(Plans all) {
      final available =
          ref.watch(storeProvider(all.provider)) != null &&
          all.plans.isNotEmpty;
      final monthly = all.byId('monthly'), yearly = all.byId('yearly');
      final plan = all.byId(_selected) ?? all.plans.firstOrNull;
      final google = all.provider == 'google';
      final offersProvider = storeOffersProvider(all.provider);
      final razorpay = all.provider == 'razorpay';
      final offers = google || razorpay ? ref.watch(offersProvider) : null;
      final pricesLoading = offers?.isLoading == true;
      final playOffers = pricesLoading ? null : offers?.asData?.value;
      PaywallPrice? priceOf(Plan? plan) {
        if (plan == null) return null;
        return switch (all.provider) {
          'google' || 'razorpay' => PaywallPrice.fromPlay(playOffers?[plan.id]),
          'fake' => PaywallPrice.fake(plan.priceInr),
          _ => null,
        };
      }

      final monthlyPrice = priceOf(monthly);
      final yearlyPrice = priceOf(yearly);
      final price = priceOf(plan);
      final missingPrices =
          (google || razorpay) &&
          !pricesLoading &&
          ((monthly != null && monthlyPrice == null) ||
              (yearly != null && yearlyPrice == null));
      final trialDays = price == null ? null : playOffers?[plan?.id]?.trialDays;
      final trialPrice = trialDays == null ? null : playOffers?[plan?.id]?.trialPrice;
      final enabled = available && !_busy && plan != null && price != null;
      pinned = Container(
        padding: const EdgeInsets.fromLTRB(20, Gap.s, 20, Gap.m),
        decoration: const BoxDecoration(
          color: Night.night950,
          border: Border(top: BorderSide(color: Night.line)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            UpiReceiverNote(name: all.upiReceiver),
            Opacity(
              opacity: enabled || pricesLoading ? 1 : .45,
              child: Material(
                color: Colors.transparent,
                child: Ink(
                  decoration: BoxDecoration(
                    color: pricesLoading ? Night.surface : null,
                    gradient: pricesLoading ? null : Night.glowDeep,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: InkWell(
                    key: const ValueKey('buy'),
                    borderRadius: BorderRadius.circular(99),
                    onTap: enabled
                        ? () => _buy(
                            all,
                            plan,
                            price,
                            trial: trialDays != null,
                          )
                        : null,
                    child: Container(
                      height: 54,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: Gap.m),
                      child: _busy
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: Colors.white,
                              ),
                            )
                          : pricesLoading
                          ? const PriceShimmer(
                              key: ValueKey('buy-price-shimmer'),
                              width: 150,
                              height: 18,
                            )
                          : Text(
                              trialDays != null
                                  ? (trialPrice == null ? s.startFreeTrial : s.startPaidTrial(trialPrice))
                                  : plan == null || price == null
                                  ? s.continueLabel
                                  : s.continueWith(
                                      planName(s, plan.id),
                                      price.text,
                                    ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: Gap.s),
            if (trialDays != null && price != null)
              Text(
                trialPrice == null
                    ? s.trialPrice(trialDays, price.text)
                    : s.paidTrialThen(trialDays, trialPrice, price.text),
                textAlign: TextAlign.center,
                style: TodayType.caption,
              ),
            Text(
              !available
                  ? s.subsUnavailable
                  : razorpay
                  ? s.autopayNote
                  : s.renewNote,
              key: const ValueKey('buy-note'),
              textAlign: TextAlign.center,
              style: TodayType.caption,
            ),
          ],
        ),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s.payChoose,
            style: TodayType.label.copyWith(color: Night.muted),
          ),
          const SizedBox(height: Gap.s),
          PlanCards(
            s: s,
            selected: plan?.id ?? _selected,
            hasMonthly: monthly != null,
            hasYearly: yearly != null,
            monthly: monthlyPrice,
            yearly: yearlyPrice,
            loading: pricesLoading,
            showPriceError: google || razorpay,
            abroad: ref.watch(abroadProvider),
            onSelect: (id) {
              setState(() => _selected = id);
              _analytics.event(AnalyticsEvent.planSelected, {
                'plan': id,
                'source': _source,
              });
            },
          ),
          if (missingPrices)
            Center(
              child: TextButton(
                key: const ValueKey('prices-retry'),
                onPressed: () => ref.invalidate(offersProvider),
                child: Text(s.retry),
              ),
            ),
          const SizedBox(height: Gap.l),
          Text(s.payWhat, style: TodayType.label.copyWith(color: Night.muted)),
          const SizedBox(height: Gap.s),
          CompareTable(s: s),
          const SizedBox(height: Gap.l),
          Text(s.payPeek, style: TodayType.label.copyWith(color: Night.muted)),
          const SizedBox(height: Gap.s),
          PeekCards(s: s),
        ],
      );
    }

    final page = Scaffold(
      backgroundColor: Night.night950,
      body: StarryBackground(
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        key: const ValueKey('paywall-close'),
                        tooltip: s.close,
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ),
                    Center(
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: Night.glow,
                          boxShadow: [
                            BoxShadow(
                              color: Night.violet.withValues(alpha: .5),
                              blurRadius: 28,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.auto_awesome_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                    const SizedBox(height: Gap.m),
                    Text(
                      s.payTitle,
                      key: const ValueKey('paywall-title'),
                      textAlign: TextAlign.center,
                      style: TodayType.hero,
                    ),
                    const SizedBox(height: Gap.s),
                    Text(
                      s.paySub,
                      textAlign: TextAlign.center,
                      style: TodayType.body,
                    ),
                    const SizedBox(height: Gap.l),
                    if (sub.premium)
                      status()
                    else
                      plans.when(
                        loading: () => const Padding(
                          padding: EdgeInsets.all(40),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                        error: (_, _) => Column(
                          children: [
                            Text(
                              s.loadError,
                              key: const ValueKey('plans-error'),
                            ),
                            TextButton(
                              key: const ValueKey('plans-retry'),
                              onPressed: () => ref.invalidate(plansProvider),
                              child: Text(s.retry),
                            ),
                          ],
                        ),
                        data: buyArea,
                      ),
                  ],
                ),
              ),
              if (pinned != null) pinned!,
            ],
          ),
        ),
      ),
    );
    return PopScope<void>(
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop || _closed) return;
        _closed = true;
        _reportClose();
      },
      child: page,
    );
  }
}
