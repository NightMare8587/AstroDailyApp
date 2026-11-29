import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/billing.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/billing.dart';
import '../../core/state/providers.dart';
import '../../core/theme/planet_icon.dart';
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

    Widget planCard(Plan p, Plans all) {
      final on = _selected == p.id;
      final monthly = all.byId('monthly');
      final save = (p.id == 'yearly' && monthly != null) ? (100 - (p.priceInr * 100 / (monthly.priceInr * 12))).round() : null;
      final unit = p.id == 'monthly' ? s.unitMonth : s.unitYear;
      final line = p.trialDays > 0 ? s.planTrialThen(p.trialDays, '${p.priceInr}', unit) : s.planPlain('${p.priceInr}', unit);
      return Expanded(
        child: GestureDetector(
          key: ValueKey('plan-${p.id}'),
          onTap: () => setState(() => _selected = p.id),
          child: Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: on ? Night.surfaceRaised : Night.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: on ? Colors.white : Night.line, width: on ? 2 : 1),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(planName(s, p.id), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(line, key: ValueKey('plan-line-${p.id}'), style: const TextStyle(color: Night.muted, fontSize: 13, height: 1.4)),
              ]),
            ),
            if (save != null && save > 0)
              Positioned(
                top: -12,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    key: const ValueKey('plan-save'),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(color: const Color(0xFF4F3DD8), borderRadius: BorderRadius.circular(99)),
                    child: Text(s.saveYearly(save), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5)),
                  ),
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
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, p) in all.plans.indexed) ...[
              if (i > 0) const SizedBox(width: 12),
              planCard(p, all),
            ],
          ]),
        ),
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
      ]),
    );
  }
}
