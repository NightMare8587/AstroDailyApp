import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/billing.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/billing.dart';
import '../../core/analytics/analytics.dart';
import '../../core/state/providers.dart';
import '../../core/toast.dart';
import '../../core/theme/planet_icon.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';

/// What Premium adds, the two plans side by side, and the buy button. For someone who already has it: when it
/// renews or ends.
class PaywallPage extends ConsumerStatefulWidget {
  const PaywallPage({super.key});
  @override
  ConsumerState<PaywallPage> createState() => _PaywallPageState();
}

class _PaywallPageState extends ConsumerState<PaywallPage> {
  String _selected = 'yearly';

  @override
  void initState() {
    super.initState();
    ref.read(analyticsProvider).event(AnalyticsEvent.paywallView);
    // A purchase the server may never have heard about (the app closed right after paying) is handed over now.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final plans = await ref.read(plansProvider.future);
        final store = ref.read(storeProvider(plans.provider));
        if (plans.provider == 'google' && store != null && !(ref.read(subscriptionProvider).value?.premium ?? false)) {
          await ref.read(subscriptionProvider.notifier).recover(store);
        }
      } catch (_) {}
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

  static String planName(Strings s, String id) => id == 'monthly' ? s.planMonthly : s.planYearly;

  Future<void> _buy(Plans plans, Strings s) async {
    final store = ref.read(storeProvider(plans.provider));
    final plan = plans.byId(_selected);
    if (store == null || plan == null) return;
    final toaster = ref.read(toasterProvider);
    setState(() => _busy = true);
    try {
      final bought = await ref.read(subscriptionProvider.notifier).buy(
            plan,
            store,
            trial: false,
            confirm: () async =>
                await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    key: const ValueKey('test-store'),
                    title: Text(s.testStoreTitle),
                    content: Text(s.testStoreBody('${plan.priceInr}', planName(s, plan.id))),
                    actions: [
                      TextButton(key: const ValueKey('test-store-no'), onPressed: () => Navigator.pop(ctx, false), child: Text(s.notNow)),
                      TextButton(key: const ValueKey('test-store-yes'), onPressed: () => Navigator.pop(ctx, true), child: Text(s.buy)),
                    ],
                  ),
                ) ??
                false,
          );
      if (bought) {
        toaster.success(s.premiumActive);
        ref.read(analyticsProvider).event(AnalyticsEvent.purchase, {'plan': plan.id, 'value': plan.priceInr.toDouble(), 'currency': 'INR'});
      }
    } catch (_) {
      toaster.error(s.purchaseFailed, key: const ValueKey('purchase-failed'));
      ref.read(analyticsProvider).event(AnalyticsEvent.purchaseFailed, {'plan': plan.id});
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final plans = ref.watch(plansProvider);
    final sub = ref.watch(subscriptionProvider).value ?? Subscription.free;

    Widget feature(IconData icon, Color color, String label, {Widget? art}) => Expanded(
          child: Column(children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: .16), border: Border.all(color: color.withValues(alpha: .35))),
              child: art ?? Icon(icon, size: 28, color: color),
            ),
            const SizedBox(height: 9),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
          ]),
        );

    Widget features() => Column(children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            feature(Icons.auto_stories_rounded, Night.violet, s.featHoroscope),
            feature(Icons.public_rounded, Night.cyan, s.featPlanets, art: const Center(child: PlanetIcon('Jupiter', size: 40))),
            feature(Icons.calendar_month_rounded, Night.teal, s.featCalendar),
          ]),
          const SizedBox(height: 22),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            feature(Icons.schedule_rounded, Night.gold, s.featMuhurta),
            feature(Icons.wb_sunny_rounded, Night.rose, s.featShubh),
            feature(Icons.chat_bubble_outline_rounded, Night.pink, s.featAsk),
          ]),
        ]);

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
        decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: Night.teal.withValues(alpha: .5))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.workspace_premium_rounded, color: Night.gold),
            const SizedBox(width: 10),
            Expanded(child: Text(s.youArePremium, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          ]),
          if (sub.plan != null) ...[
            const SizedBox(height: 8),
            Text(planName(s, sub.plan!), style: const TextStyle(color: Night.muted, fontSize: 14)),
          ],
          if (line.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(line, key: const ValueKey('premium-line'), style: const TextStyle(fontSize: 14)),
          ],
          if (sub.provider == 'fake') ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: [
              if (sub.autoRenewing) OutlinedButton(key: const ValueKey('test-cancel'), onPressed: () => ref.read(subscriptionProvider.notifier).fakeCancel(), child: Text(s.testCancel)),
              OutlinedButton(key: const ValueKey('test-end'), onPressed: () => ref.read(subscriptionProvider.notifier).fakeExpire(), child: Text(s.testEnd)),
            ]),
          ],
        ]),
      );
    }

    Widget buyArea(Plans all) {
      final available = ref.watch(storeProvider(all.provider)) != null && all.plans.isNotEmpty;
      final monthly = all.byId('monthly'), yearly = all.byId('yearly');
      final both = monthly != null && yearly != null;
      final plan = all.byId(_selected) ?? all.plans.firstOrNull;
      final save = both ? (100 - (yearly.priceInr * 100 / (monthly.priceInr * 12))).round() : 0;
      final enabled = available && !_busy && plan != null;
      final storePrices = ref.watch(storePricesProvider(all.provider)).value ?? const <String, String>{};
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (both)
          Container(
            padding: const EdgeInsets.fromLTRB(18, 8, 10, 8),
            decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(99), border: Border.all(color: Night.line)),
            child: Row(children: [
              Expanded(
                child: Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(s.planYearly, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                  if (save > 0)
                    Container(
                      key: const ValueKey('plan-save'),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(color: Night.teal.withValues(alpha: .2), borderRadius: BorderRadius.circular(99)),
                      child: Text(s.saveYearly(save), style: const TextStyle(color: Night.teal, fontWeight: FontWeight.w700, fontSize: 12.5)),
                    ),
                ]),
              ),
              Switch(
                key: const ValueKey('plan-toggle'),
                value: _selected == 'yearly',
                activeThumbColor: Colors.white,
                activeTrackColor: Night.violet,
                onChanged: (on) {
                  setState(() => _selected = on ? 'yearly' : 'monthly');
                  ref.read(analyticsProvider).event(AnalyticsEvent.planSelected, {'plan': _selected});
                },
              ),
            ]),
          ),
        if (plan != null) ...[
          const SizedBox(height: 24),
          Center(
            child: Text.rich(
              key: ValueKey('plan-price-${plan.id}'),
              TextSpan(children: [
                TextSpan(text: storePrices[plan.id] ?? '₹${plan.priceInr}', style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w800)),
                TextSpan(text: ' \u2060/\u2060 ${plan.id == 'monthly' ? s.unitMonth : s.unitYear}', style: const TextStyle(fontSize: 17, color: Night.muted)),
              ]),
            ),
          ),
        ],
        const SizedBox(height: 22),
        Opacity(
          opacity: enabled ? 1 : .45,
          child: Material(
            color: Colors.transparent,
            child: Ink(
              decoration: BoxDecoration(gradient: Night.glowDeep, borderRadius: BorderRadius.circular(18)),
              child: InkWell(
                key: const ValueKey('buy'),
                borderRadius: BorderRadius.circular(18),
                onTap: enabled ? () => _buy(all, s) : null,
                child: Container(
                  height: 54,
                  alignment: Alignment.center,
                  child: _busy
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                      : Text(s.continueLabel, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(available ? s.renewNote : s.subsUnavailable, key: const ValueKey('buy-note'), textAlign: TextAlign.center, style: const TextStyle(color: Night.muted, fontSize: 12, height: 1.5)),
      ]);
    }

    return Scaffold(
      backgroundColor: Night.night950,
      body: StarryBackground(
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 28), children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(key: const ValueKey('paywall-close'), tooltip: s.close, onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.close_rounded)),
            ),
            Text(s.premium, textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(s.premiumSubtitle, textAlign: TextAlign.center, style: const TextStyle(color: Night.muted, fontSize: 15)),
            const SizedBox(height: 30),
            Text(s.unlockAll, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 22),
            features(),
            const SizedBox(height: 34),
            if (sub.premium)
              status()
            else
              plans.when(
                loading: () => const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
                error: (_, _) => Column(children: [
                  Text(s.loadError, key: const ValueKey('plans-error')),
                  TextButton(key: const ValueKey('plans-retry'), onPressed: () => ref.invalidate(plansProvider), child: Text(s.retry)),
                ]),
                data: buyArea,
              ),
          ]),
        ),
      ),
    );
  }
}
