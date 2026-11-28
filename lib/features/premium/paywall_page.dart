import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/billing.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/billing.dart';
import '../../core/state/providers.dart';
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
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(subscriptionProvider.notifier).buy(
            plan,
            store,
            trial: plan.trialDays > 0,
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
    } catch (_) {
      messenger.showSnackBar(SnackBar(key: const ValueKey('purchase-failed'), content: Text(s.purchaseFailed)));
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

    Widget benefit(String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.check_rounded, size: 22, color: Night.violet),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 15, height: 1.35))),
          ]),
        );

    Widget planCard(Plan p, Plans all) {
      final on = _selected == p.id;
      final monthly = all.byId('monthly');
      final save = (p.id == 'yearly' && monthly != null) ? (100 - (p.priceInr * 100 / (monthly.priceInr * 12))).round() : null;
      return Expanded(
        child: GestureDetector(
          key: ValueKey('plan-${p.id}'),
          onTap: () => setState(() => _selected = p.id),
          child: Stack(clipBehavior: Clip.none, children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: on ? Night.surfaceRaised : Night.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: on ? Night.violet : Night.line, width: on ? 2 : 1),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(planName(s, p.id), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: on ? Night.text : Night.muted)),
                const SizedBox(height: 6),
                Text('₹${p.priceInr}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                SizedBox(
                  height: 24,
                  child: save != null && save > 0
                      ? Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(color: Night.gold.withValues(alpha: .16), borderRadius: BorderRadius.circular(99)),
                            child: Text(s.saveYearly(save), style: const TextStyle(color: Night.gold, fontWeight: FontWeight.w700, fontSize: 11.5)),
                          ),
                        )
                      : null,
                ),
                const SizedBox(height: 8),
                Text(p.id == 'monthly' ? s.billedMonthly : s.billedYearly, style: const TextStyle(color: Night.muted, fontSize: 12.5)),
              ]),
            ),
            if (on)
              Positioned(
                top: -8,
                right: -6,
                child: Container(
                  key: ValueKey('plan-check-${p.id}'),
                  width: 24,
                  height: 24,
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: Night.glowDeep),
                  child: const Icon(Icons.check_rounded, size: 16, color: Colors.white),
                ),
              ),
          ]),
        ),
      );
    }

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
      final plan = all.byId(_selected);
      final enabled = available && !_busy;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (i, p) in all.plans.indexed) ...[
            if (i > 0) const SizedBox(width: 12),
            planCard(p, all),
          ],
        ]),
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
                      : Text(plan != null && plan.trialDays > 0 ? s.startTrial(plan.trialDays) : s.premium,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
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
      body: Stack(children: [
        // The header glow fades into the page background.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 420,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Night.violetGlow.withValues(alpha: .95), Night.indigo.withValues(alpha: .5), Night.night950],
              ),
            ),
          ),
        ),
        SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 28), children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(key: const ValueKey('paywall-close'), tooltip: s.close, onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.close_rounded)),
            ),
            Text(s.premium, textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(s.premiumSubtitle, textAlign: TextAlign.center, style: const TextStyle(color: Night.muted, fontSize: 15)),
            const SizedBox(height: 22),
            Center(
              child: Container(
                key: const ValueKey('paywall-emblem'),
                width: 104,
                height: 104,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: Night.glowDeep,
                  boxShadow: [BoxShadow(color: Night.violet.withValues(alpha: .55), blurRadius: 40, spreadRadius: 2)],
                ),
                child: const Icon(Icons.auto_awesome_rounded, size: 50, color: Colors.white),
              ),
            ),
            const SizedBox(height: 30),
            benefit(s.premiumBenefitTimes),
            benefit(s.premiumBenefitText),
            benefit(s.premiumBenefitCalendar),
            benefit(s.premiumBenefitChat),
            const SizedBox(height: 26),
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
      ]),
    );
  }
}
