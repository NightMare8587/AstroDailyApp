import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics.dart';
import '../../core/api/billing.dart';
import '../../core/i18n/open_start_strings.dart';
import '../../core/state/billing.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../today/today_style.dart';

import 'offer_clip.dart';
import 'paywall_price.dart';
import 'premium_account_card.dart';
import 'premium_button.dart';
import 'price_shimmer.dart';
import 'purchase.dart';
import 'terms_line.dart';

class OfferPaywallPage extends ConsumerStatefulWidget {
  const OfferPaywallPage({
    super.key,
    required this.source,
    this.date,
    this.subject,
  });
  final String source;
  final DateTime? date;
  final String? subject;

  static Future<void> open(
    BuildContext context,
    String source, {
    DateTime? date,
    String? subject,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => OfferPaywallPage(
        source: source,
        date: date,
        subject: subject,
      ),
    ),
  );

  @override
  ConsumerState<OfferPaywallPage> createState() => _OfferPaywallPageState();
}

class _OfferPaywallPageState extends ConsumerState<OfferPaywallPage> {
  late final Analytics _analytics;
  bool _buying = false;
  bool _closing = false; // the clip falls silent at once, not when the page has slid away
  bool _bought = false;
  String? _failure;

  @override
  void initState() {
    super.initState();
    _analytics = ref.read(analyticsProvider);
    _analytics.event(AnalyticsEvent.paywallView, {'source': widget.source});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final early = widget.source == 'first' || widget.source == 'first_skip';
        paywallOpened(ref, reportSeen: !early).ignore();
      }
    });
  }

  Future<void> _buy(
    Plans plans,
    Plan plan,
    PaywallPrice price,
    int? days,
  ) async {
    if (_buying || ref.read(subscriptionProvider).value?.premium == true) {
      return;
    }
    setState(() {
      _buying = true;
      _failure = null;
    });
    final bought = await purchasePlan(
      context,
      ref,
      plans: plans,
      plan: plan,
      price: price,
      trial: days != null,
      shownTrialDays: days,
      source: widget.source,
      onError: (message) {
        if (mounted) setState(() => _failure = message);
      },
    );
    if (!mounted) return;
    setState(() {
      _buying = false;
      _bought = bought;
    });
    if (bought && ModalRoute.isCurrentOf(context) == true) {
      await Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).s;
    final (title, subtitle) = s.offerHeadline(
      widget.source,
      date: widget.date,
      subject: widget.subject,
    );
    final sub = ref.watch(subscriptionProvider).value ?? Subscription.free;
    final padding = MediaQuery.paddingOf(context);

    return PopScope<void>(
      onPopInvokedWithResult: (popped, _) {
        if (popped) setState(() => _closing = true);
        if (popped && !_bought) {
          _analytics.event(AnalyticsEvent.paywallClosed, {
            'source': widget.source,
          });
        }
      },
      child: Scaffold(
        backgroundColor: Night.night950,
        body: StarryBackground(
          child: LayoutBuilder(
            builder: (context, bounds) {
              return Stack(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // With very large text the video gets smaller; only past that do the words shrink. They are never
                      // cut, and the button and price below never move.
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, space) => Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: OfferClip(hold: _buying || _closing)),
                              ConstrainedBox(
                                // Some video stays above, so the close button never lies on the words.
                                constraints: BoxConstraints(
                                  maxHeight: math.max(space.maxHeight - padding.top - 96, math.min(space.maxHeight, 96)),
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: SizedBox(
                                    width: space.maxWidth,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: Gap.l),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                        children: [
                                          Text(
                                            title,
                                            key: const ValueKey('paywall-title'),
                                            style: const TextStyle(fontSize: 24, height: 1.15, fontWeight: FontWeight.w800),
                                          ),
                                          if (subtitle.isNotEmpty) const SizedBox(height: Gap.s),
                                          if (subtitle.isNotEmpty)
                                            Text(
                                              subtitle,
                                              key: const ValueKey('paywall-subtitle'),
                                              style: const TextStyle(fontSize: 16, color: Night.muted, height: 1.35),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(Gap.l, Gap.m, Gap.l, padding.bottom + Gap.m),
                        child: sub.premium
                            ? ConstrainedBox(
                                constraints: BoxConstraints(maxHeight: bounds.maxHeight * .45),
                                child: SingleChildScrollView(child: PremiumAccountCard(subscription: sub)),
                              )
                            : _offer(),
                      ),
                    ],
                  ),
                  Positioned(
                    top: padding.top,
                    right: Gap.s,
                    child: OfferClipControl(
                      key: const ValueKey('paywall-close'),
                      tooltip: s.close,
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: Icons.close,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _offer() {
    final s = ref.watch(settingsProvider).s;
    final plans = ref.watch(plansProvider);
    final all = plans.asData?.value;
    final plan = all?.byId('monthly');
    final onPlay =
        all?.provider == 'google' && ref.watch(storeProvider('google')) != null;
    final offers = onPlay && plan != null
        ? ref.watch(storeOffersProvider('google'))
        : null;
    if (plans.isLoading || offers?.isLoading == true) {
      return const Center(
        child: PriceShimmer(
          key: ValueKey('buy-price-shimmer'),
          width: 160,
          height: 24,
        ),
      );
    }
    final offer = offers?.asData?.value['monthly'];
    final price = PaywallPrice.fromPlay(offer);
    if (all == null || (onPlay && plan != null && price == null)) {
      return Column(
        children: [
          Text(
            s.loadError,
            key: const ValueKey('plans-error'),
            textAlign: TextAlign.center,
          ),
          TextButton(
            key: const ValueKey('prices-retry'),
            onPressed: () {
              ref.invalidate(plansProvider);
              ref.invalidate(storeOffersProvider('google'));
            },
            child: Text(s.retry),
          ),
        ],
      );
    }
    if (plan == null || price == null) {
      return Text(s.subsUnavailable, textAlign: TextAlign.center);
    }
    final days = offer?.trialPrice == null && (offer?.trialDays ?? 0) > 0
        ? offer?.trialDays
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PremiumButton(
          actionKey: const ValueKey('buy'),
          label: days == null ? s.subscribeMonthly : s.startFreeDays(days),
          busy: _buying,
          onTap: () => _buy(all, plan, price, days),
        ),
        const SizedBox(height: Gap.s),
        TermsLine(
          s.monthlyOfferTerms(price.text, days: days),
          key: const ValueKey('buy-note'),
          style: const TextStyle(
            fontSize: 12.5,
            height: 1.4,
            color: Night.muted,
          ),
        ),
        if (_failure case final failure?) ...[
          const SizedBox(height: Gap.s),
          Text(
            failure,
            key: const ValueKey('purchase-failed'),
            style: const TextStyle(color: Night.rose),
          ),
        ],
      ],
    );
  }
}
