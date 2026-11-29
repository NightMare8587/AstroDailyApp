import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/billing.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/billing.dart';
import '../../core/analytics/analytics.dart';
import '../../core/state/providers.dart';
import '../../core/toast.dart';
import '../auth/account_section.dart';
import '../../core/theme/tokens.dart';
import '../premium/paywall_page.dart';
import 'city_picker.dart';

class MeScreen extends ConsumerWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final ctl = ref.read(settingsProvider.notifier);
    Widget langChip(String code, String label) {
      final on = settings.lang == code;
      return GestureDetector(
        key: ValueKey('lang-$code'),
        onTap: () => ctl.setLang(code),
        child: Container(
          margin: const EdgeInsets.only(right: 8),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(color: on ? Colors.white : Night.surfaceRaised, borderRadius: BorderRadius.circular(99)),
          child: Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: on ? Night.night950 : Night.text)),
        ),
      );
    }

    return SafeArea(
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
        Text(s.me, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 22)),
        const SizedBox(height: 18),
        const AccountSection(),
        const SizedBox(height: 16),
        const _PremiumRow(),
        const SizedBox(height: 26),
        Text(s.language, style: const TextStyle(color: Night.muted, fontSize: 12.5)),
        const SizedBox(height: 8),
        Row(children: [langChip('en', 'English'), langChip('hi', 'हिन्दी')]),
        const SizedBox(height: 28),
        Text(s.homeCity, style: const TextStyle(color: Night.muted, fontSize: 12.5)),
        const SizedBox(height: 8),
        InkWell(
          key: const ValueKey('me-city'),
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CityPickerPage())),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: Night.line)),
            child: Row(children: [
              const Icon(Icons.place_outlined, size: 20, color: Night.cyan),
              const SizedBox(width: 10),
              Expanded(child: Text(settings.homePlace?.label(settings.lang) ?? s.defaultCity, style: const TextStyle(fontWeight: FontWeight.w700))),
              Text(s.changeCity, style: const TextStyle(color: Night.violet, fontWeight: FontWeight.w700, fontSize: 13)),
            ]),
          ),
        ),
        if (ref.watch(widgetPinnerProvider) != null) ...[
          const SizedBox(height: 28),
          InkWell(
            key: const ValueKey('me-add-widget'),
            borderRadius: BorderRadius.circular(16),
            onTap: () async {
              ref.read(analyticsProvider).event(AnalyticsEvent.widgetAddRequested);
              final added = await ref.read(widgetPinnerProvider)!.request();
              if (!added && context.mounted) {
                // This phone's launcher cannot be asked: say how to add it by hand.
                ref.read(toasterProvider).info(s.widgetManual, key: const ValueKey('widget-manual'), duration: const Duration(seconds: 6));
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: Night.line)),
              child: Row(children: [
                const Icon(Icons.widgets_outlined, size: 20, color: Night.cyan),
                const SizedBox(width: 10),
                Expanded(child: Text(s.homeWidget, style: const TextStyle(fontWeight: FontWeight.w700))),
                Text(s.addWidget, style: const TextStyle(color: Night.violet, fontWeight: FontWeight.w700, fontSize: 13)),
              ]),
            ),
          ),
        ],
        if (ref.watch(pushServiceProvider) != null) ...[
          const SizedBox(height: 28),
          _TransitAlertsRow(s: s),
        ],
        const SizedBox(height: 28),
        Text(s.about, style: const TextStyle(color: Night.muted, fontSize: 12, height: 1.5)),
      ]),
    );
  }
}

class _TransitAlertsRow extends ConsumerWidget {
  const _TransitAlertsRow({required this.s});
  final Strings s;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref.watch(transitAlertsProvider);
    final ctl = ref.read(transitAlertsProvider.notifier);
    Future<void> change(bool on) async {
      final toaster = ref.read(toasterProvider);
      ref.read(analyticsProvider).event(AnalyticsEvent.remindersToggled, {'on': on ? 1 : 0});
      try {
        await ctl.set(on);
        if (ctl.denied) toaster.info(s.notifyDenied, key: const ValueKey('alerts-denied'), duration: const Duration(seconds: 6));
      } catch (_) {
        toaster.error(s.loadError, key: const ValueKey('alerts-error'));
      }
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: Night.line)),
      child: Row(children: [
        const Icon(Icons.notifications_none_rounded, size: 20, color: Night.cyan),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.transitAlerts, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(s.transitAlertsNote, style: const TextStyle(color: Night.muted, fontSize: 12.5, height: 1.4)),
          ]),
        ),
        Switch(key: const ValueKey('me-transit-alerts'), value: alerts.value ?? false, onChanged: alerts.isLoading ? null : change),
      ]),
    );
  }
}

class _PremiumRow extends ConsumerWidget {
  const _PremiumRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final sub = ref.watch(subscriptionProvider).value ?? Subscription.free;
    String subtitle() {
      if (!sub.premium) return s.seeWhatPremiumAdds;
      final d = sub.expiresAt;
      if (d == null) return s.youArePremium;
      String date;
      try {
        date = DateFormat('d MMM y', settings.lang == 'hi' ? 'hi' : 'en').format(d);
      } catch (_) {
        date = '${d.year}-${d.month}-${d.day}';
      }
      return sub.trial ? s.premiumTrialEnds(date) : (sub.autoRenewing ? s.premiumRenews(date) : s.premiumEnds(date));
    }

    return InkWell(
      key: const ValueKey('me-premium'),
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PaywallPage())),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: sub.premium ? Night.teal.withValues(alpha: .5) : Night.line)),
        child: Row(children: [
          const Icon(Icons.workspace_premium_rounded, size: 22, color: Night.gold),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.premium, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(subtitle(), key: const ValueKey('me-premium-line'), style: const TextStyle(color: Night.muted, fontSize: 12.5)),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: Night.muted),
        ]),
      ),
    );
  }
}
