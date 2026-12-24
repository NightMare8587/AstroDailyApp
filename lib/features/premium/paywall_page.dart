import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/billing.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/billing.dart';
import '../../core/analytics/analytics.dart';
import '../../core/state/auth.dart';
import '../../core/state/providers.dart';
import '../../core/toast.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../today/today_style.dart';
import 'paywall_parts.dart';

/// What Premium adds, the two plans side by side, and the buy button. For someone who already has it: when it
/// renews or ends.
class PaywallPage extends ConsumerStatefulWidget {
  const PaywallPage({super.key, required this.source});

  final String source;

  static void open(BuildContext context, String source) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => PaywallPage(source: source)));

  static void openLocked(BuildContext context, String feature, {String? source}) {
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
    if (ref.read(authProvider).signedIn) unawaited(_recordView());
    // A purchase the server may never have heard about (the app closed right after paying) is handed over now.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final plans = await ref.read(plansProvider.future);
        if (!mounted) return;
        final store = ref.read(storeProvider(plans.provider));
        if (plans.provider == 'google' &&
            store != null &&
            !(ref.read(subscriptionProvider).value?.premium ?? false)) {
          await ref.read(subscriptionProvider.notifier).recover(store);
        }
      } catch (_) {}
    });
  }

  Future<void> _recordView() async {
    try {
      await ref.read(apiClientProvider).paywallSeen();
    } catch (_) {} // A failed view report should never interrupt the paywall.
  }

  bool _busy = false;

  String _date(DateTime d, String lang) {
    try {
      return DateFormat('d MMM y', lang == 'hi' ? 'hi' : 'en').format(d);
    } catch (_) {
      return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    }
  }

  static String planName(Strings s, String id) =>
      id == 'monthly' ? s.planMonthly : s.planYearly;

  Future<void> _buy(Plans plans, Plan plan, Strings s, {required bool trial}) async {
    final store = ref.read(storeProvider(plans.provider));
    if (store == null || _busy) return;
    final toaster = ref.read(toasterProvider);
    final params = {'plan': plan.id, 'source': _source};
    setState(() => _busy = true);
    _analytics.event(AnalyticsEvent.purchaseStarted, params);
    try {
      final bought = await ref
          .read(subscriptionProvider.notifier)
          .buy(
            plan,
            store,
            trial: trial,
            confirm: () async =>
                await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    key: const ValueKey('test-store'),
                    title: Text(s.testStoreTitle),
                    content: Text(
                      s.testStoreBody('${plan.priceInr}', planName(s, plan.id)),
                    ),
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
                false,
          );
      if (bought) {
        _bought = true;
        toaster.success(s.premiumActive);
        if (trial) {
          _analytics.event(AnalyticsEvent.trialStart, params);
        } else {
          _analytics.event(AnalyticsEvent.purchase, {
            ...params,
            'value': plan.priceInr.toDouble(),
            'currency': 'INR',
          });
        }
      } else {
        _analytics.event(AnalyticsEvent.purchaseCancelled, params);
      }
    } catch (_) {
      toaster.error(s.purchaseFailed, key: const ValueKey('purchase-failed'));
      if (mounted && trial) ref.invalidate(storeOffersProvider(plans.provider));
      _analytics.event(AnalyticsEvent.purchaseFailed, params);
    } finally {
      _busy = false;
      if (mounted) setState(() {});
      _reportClose();
    }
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
          ? s.premiumTrialEnds(_date(end, settings.lang))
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
      final offers = ref.watch(storeOffersProvider(all.provider));
      final offer = offers.value?[plan?.id];
      final trialDays = all.provider == 'google' ? offer?.trialDays : null;
      final enabled =
          available && !_busy && plan != null && (all.provider != 'google' || !offers.isLoading);
      final priceText = plan == null
          ? ''
          : (offer?.price ?? '\u20B9${plan.priceInr}');
      pinned = Container(
        padding: const EdgeInsets.fromLTRB(20, Gap.s, 20, Gap.m),
        decoration: const BoxDecoration(
          color: Night.night950,
          border: Border(top: BorderSide(color: Night.line)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Opacity(
              opacity: enabled ? 1 : .45,
              child: Material(
                color: Colors.transparent,
                child: Ink(
                  decoration: BoxDecoration(
                    gradient: Night.glowDeep,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: InkWell(
                    key: const ValueKey('buy'),
                    borderRadius: BorderRadius.circular(99),
                    onTap: enabled ? () => _buy(all, plan, s, trial: trialDays != null) : null,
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
                          : Text(
                              trialDays != null
                                  ? s.startFreeTrial
                                  : plan == null
                                  ? s.continueLabel
                                  : s.continueWith(
                                      planName(s, plan.id),
                                      priceText,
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
            if (trialDays != null)
              Text(
                s.trialPrice(trialDays, priceText),
                textAlign: TextAlign.center,
                style: TodayType.caption,
              ),
            Text(
              available ? s.renewNote : s.subsUnavailable,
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
            price: (id) => offers.value?[id]?.price,
            monthlyInr: monthly?.priceInr,
            yearlyInr: yearly?.priceInr,
            onSelect: (id) {
              setState(() => _selected = id);
              _analytics.event(AnalyticsEvent.planSelected, {
                'plan': id,
                'source': _source,
              });
            },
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
