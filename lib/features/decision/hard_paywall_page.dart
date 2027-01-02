import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics.dart';
import '../../core/api/billing.dart';
import '../../core/state/auth.dart';
import '../../core/state/billing.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../ask/dhruv_avatar.dart';
import '../premium/paywall_price.dart';
import '../premium/price_shimmer.dart';
import '../premium/purchase.dart';
import '../premium/terms_line.dart';
import '../premium/upi_receiver_note.dart';
import 'account_button.dart';
import 'paywall_button.dart';
import 'paywall_video.dart';

/// Screen 3 behind the hard paywall: one reason, one price, one button. The price and the free days are Google Play's;
/// without a trial for this account nothing here says free. An earlier purchase is restored quietly on opening. Buying unlocks the account, and [Root] then
/// closes this. The server's clip plays on top when there is one; without it, or if it fails, Dhruv is there instead.
class HardPaywallPage extends ConsumerStatefulWidget {
  const HardPaywallPage({super.key, required this.choice});
  final String choice;

  @override
  ConsumerState<HardPaywallPage> createState() => _HardPaywallPageState();
}

class _HardPaywallPageState extends ConsumerState<HardPaywallPage> {
  static const _source = 'decision';
  bool _busy = false;
  bool _clipFailed = false;
  bool _bought = false;
  bool _closing = false; // the clip falls silent at once, not when the page has slid away
  bool _left = false; // went back while still locked
  late final Analytics _analytics;
  final _reported = <String>{};

  /// At most once per visit.
  void _once(String event) {
    if (_reported.add(event)) _analytics.event(event, {'choice': widget.choice});
  }

  /// Someone may go back while the store is still answering, so this waits for that.
  void _reportClose() {
    if (_left && !_busy && !_bought) _analytics.event(AnalyticsEvent.paywallClosed, {'source': _source, 'choice': widget.choice});
  }

  @override
  void initState() {
    super.initState();
    _analytics = ref.read(analyticsProvider);
    _analytics.event(AnalyticsEvent.paywallView, {'source': _source, 'choice': widget.choice});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(paywallOpened(ref));
    });
  }

  Future<void> _buy(Plans plans, Plan plan, PaywallPrice price, {required bool trial}) async {
    if (_busy) return;
    setState(() => _busy = true);
    _bought = await purchasePlan(
      context,
      ref,
      plans: plans,
      plan: plan,
      price: price,
      trial: trial,
      source: _source,
      extra: {'choice': widget.choice, 'trial': trial ? 1 : 0},
    );
    _busy = false;
    if (mounted) setState(() {});
    _reportClose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).s;
    final plansNow = ref.watch(plansProvider);
    final plans = plansNow.value;
    final plan = plans?.byId('monthly');
    final clip = _clipFailed ? null : plans?.clip;
    final razorpay = plans?.provider == 'razorpay';
    final offers = razorpay || plans?.provider == 'google' ? ref.watch(storeOffersProvider(plans!.provider)) : null;
    final loading = plansNow.isLoading || (offers?.isLoading ?? false);
    final offer = offers?.value?['monthly'];
    final price = plan == null || loading
        ? null
        : switch (plans!.provider) {
            'google' || 'razorpay' => PaywallPrice.fromPlay(offer),
            'fake' => PaywallPrice.fake(plan.priceInr),
            _ => null,
          };
    final days = price == null ? null : offer?.trialDays;
    final trialPrice = days == null ? null : offer?.trialPrice; // null: the trial is free
    final closed = plans != null && (plan == null || ref.watch(storeProvider(plans.provider)) == null);
    // The already large lines grow less with the phone's text size, which leaves the clip and the button room.
    final large = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15);
    if (!loading && price == null) _once(AnalyticsEvent.paywallPriceFailed);
    const small = TextStyle(fontSize: 13, color: Night.muted);
    final screen = MediaQuery.paddingOf(context);
    const big = TextStyle(fontWeight: FontWeight.w800, height: 1.2, color: Night.text);

    final Widget offerText;
    if (loading) {
      offerText = const Center(child: PriceShimmer(key: ValueKey('hard-price-loading'), width: 180, height: 34));
    } else if (price == null) {
      offerText = Column(children: [
        Text(closed ? s.subsUnavailable : s.pricesUnavailable, key: const ValueKey('hard-no-price'), textAlign: TextAlign.center, style: small),
        TextButton(
          key: const ValueKey('hard-price-retry'),
          onPressed: () {
            ref.invalidate(plansProvider);
            ref.invalidate(storeOffersProvider);
          },
          child: Text(s.retry),
        ),
      ]);
    } else if (days != null) {
      offerText = Column(children: [
        Text(trialPrice == null ? s.hardFree(days) : s.hardPaidTrial(days, trialPrice), key: const ValueKey('hard-free'), textScaler: large, textAlign: TextAlign.center, style: big.copyWith(fontSize: 36)),
        // Small, but it stays readable and right above the button: Google Play requires the price after the trial.
        Text(s.hardThen(price.text), key: const ValueKey('hard-then'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Night.muted.withValues(alpha: .75))),
      ]);
    } else {
      offerText = Text(s.hardPerMonth(price.text), key: const ValueKey('hard-price'), textScaler: large, textAlign: TextAlign.center, style: big.copyWith(fontSize: 26));
    }

    return PopScope<void>(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) setState(() => _closing = true);
        // Unlocking (bought or restored) and signing out close this page too, and neither is walking away.
        if (!didPop || _left || !ref.read(authProvider).locked) return;
        _left = true;
        _reportClose();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
        child: Scaffold(
          backgroundColor: Night.night950,
          body: StarryBackground(
            // Fills the screen, and scrolls when the phone is short or the text is large.
            child: LayoutBuilder(
              // On a short phone the rest is held to 1.6 times too, or the top would shrink to nothing.
              builder: (context, box) => MediaQuery.withClampedTextScaling(
                maxScaleFactor: box.maxHeight - screen.vertical < 700 ? 1.6 : double.infinity,
                child: SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: IntrinsicHeight(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Expanded(
                          // Under the status bar, edge to edge, in the height the rest leaves. It asks for none itself (a Stack
                          // does not count what is positioned), so on a short phone it shrinks before the button is pushed off.
                          child: Stack(children: [
                            Positioned.fill(
                              child: clip == null
                                  ? const _Waiting()
                                  : PaywallVideo(
                                      key: ValueKey(clip.url),
                                      clip: clip,
                                      hold: _busy || _closing,
                                      waiting: const _Waiting(),
                                      report: _once,
                                      onFailed: () => setState(() => _clipFailed = true),
                                    ),
                            ),
                            // Across from the clip's sound button. Not while paying: that must end on this account.
                            Positioned(top: screen.top, left: 6, child: AccountButton(overVideo: true, enabled: !_busy)),
                          ]),
                        ),
                        SafeArea(
                          top: false,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              Text(
                                s.hardHeadline(widget.choice),
                                key: const ValueKey('hard-headline'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: Color(0xFFD6D3EE)),
                              ),
                              if (clip == null) ...[
                                const SizedBox(height: 4),
                                Text(s.hardSub, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: Night.muted)),
                                const SizedBox(height: 10),
                              ],
                              const SizedBox(height: 6),
                              offerText,
                              SizedBox(height: plans?.upiReceiver != null ? 10 : 22), // the line takes most of its room from this gap
                              UpiReceiverNote(name: plans?.upiReceiver),
                              PaywallButton(
                                key: const ValueKey('hard-buy'),
                                label: days == null ? s.hardSubscribe : trialPrice == null ? s.startFreeTrial : s.startPaidTrial(trialPrice),
                                busy: _busy,
                                onTap: price == null || closed ? null : () => _buy(plans!, plan!, price, trial: days != null),
                              ),
                              const SizedBox(height: 12),
                              TermsLine(
                                razorpay ? s.autopayNote : s.hardRenews,
                                key: const ValueKey('hard-renews'),
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 10.5, color: Night.muted.withValues(alpha: .6)),
                              ),
                            ]),
                          ),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What is at the top without a clip, and until its first frame.
class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) => const SafeArea(
        bottom: false,
        child: Padding(padding: EdgeInsets.symmetric(horizontal: 20, vertical: 16), child: FittedBox(fit: BoxFit.scaleDown, child: _Hero())),
      );
}

/// Dhruv with a glow, inside a tilted orbit that carries two planets.
class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) => const SizedBox(
        height: 180,
        width: 320,
        child: Stack(alignment: Alignment.center, children: [
          CustomPaint(size: Size.infinite, painter: _Orbit()),
          DecoratedBox(
            decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: Night.violet, blurRadius: 48)]),
            child: DhruvAvatar(size: 104),
          ),
        ]),
      );
}

class _Orbit extends CustomPainter {
  const _Orbit();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..rotate(-.2);
    final orbit = Rect.fromCenter(center: Offset.zero, width: size.width * .86, height: size.height * .62);
    canvas
      ..drawOval(
        orbit,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = Night.violet.withValues(alpha: .45),
      )
      ..drawCircle(orbit.centerLeft + const Offset(12, 22), 11, Paint()..color = Night.gold)
      ..drawCircle(orbit.centerRight + const Offset(-18, -30), 7, Paint()..color = Night.cyan)
      ..restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
