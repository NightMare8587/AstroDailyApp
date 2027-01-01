import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/billing.dart';
import '../../core/i18n/open_start_strings.dart';
import '../../core/state/auth.dart';
import '../../core/state/billing.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../../core/toast.dart';
import 'cancel_autopay_button.dart';

class PremiumAccountCard extends ConsumerWidget {
  const PremiumAccountCard({
    super.key,
    required this.subscription,
    this.onOpen,
  });
  final Subscription subscription;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final sub = subscription;
    final onPlay =
        sub.source == 'google' ||
        (sub.source == null && sub.provider == 'google');
    final date = sub.expiresAt;
    final dateText = date == null
        ? null
        : DateFormat(s.lang == 'hi' ? 'd MMMM y' : 'd MMM y', s.lang).format(date);
    final account = ref.watch(authProvider.select((auth) => auth.user?.id));
    final savedPrice = ref
        .watch(sharedPreferencesProvider)
        .getString(trialPriceKey(account, date));
    final renewal = sub.renewalPrice;
    final verifiedPrice = renewal == null
        ? null
        : NumberFormat.simpleCurrency(
            name: renewal.currency,
            locale: s.lang,
            decimalDigits: renewal.amountMicros % 1000000 == 0 ? 0 : null,
          ).format(renewal.amountMicros / 1000000);
    final playPrice =
        onPlay && sub.trial && sub.autoRenewing && sub.plan == 'monthly'
        ? verifiedPrice ?? savedPrice
        : null;
    final line = dateText == null
        ? null
        : switch (sub) {
            Subscription(trial: true, autoRenewing: true)
                when playPrice != null =>
              s.trialCharge(playPrice, dateText),
            Subscription(trial: true) => dateText,
            Subscription(autoRenewing: true) => s.premiumRenews(dateText),
            _ => s.premiumEnds(dateText),
          };

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
      decoration: BoxDecoration(
        color: Night.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Night.teal.withValues(alpha: .6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: const ValueKey('me-premium'),
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  const Icon(
                    Icons.workspace_premium_rounded,
                    size: 22,
                    color: Night.gold,
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(s.premiumAccountTitle)),
                ],
              ),
            ),
          ),
          if (line != null)
            Text(
              line,
              key: const ValueKey('me-premium-line'),
              style: const TextStyle(
                fontSize: 16,
                height: 1.4,
                fontWeight: FontWeight.w700,
              ),
            ),
          if (onPlay) ...[
            const SizedBox(height: 8),
            const Divider(height: 1, color: Night.line),
            InkWell(
              key: const ValueKey('manage-subscription'),
              onTap: () async {
                final toaster = ref.read(toasterProvider);
                try {
                  if (await launchUrl(
                    Uri.https(
                      'play.google.com',
                      '/store/account/subscriptions',
                      {'package': 'com.consumers.astrodaily', 'sku': 'premium'},
                    ),
                    mode: LaunchMode.externalApplication,
                  )) {
                    return;
                  }
                } catch (_) {
                  // Show the same error when the store link has no handler.
                }
                toaster.error(s.loadError);
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    Expanded(child: Text(s.manageSubscription)),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: Night.muted,
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (sub.source == 'razorpay' && sub.autoRenewing)
            const CancelAutopayButton(),
        ],
      ),
    );
  }
}
