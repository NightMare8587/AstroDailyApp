import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/starry_background.dart';
import '../core/theme/tokens.dart';
import 'paywall_video.dart';

/// Preview of screen 3: the button first, "3 days free" second, everything else quiet.
/// No purchase is wired up.
class PaywallScreen extends StatelessWidget {
  const PaywallScreen({super.key});

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      backgroundColor: Night.night950,
      body: StarryBackground(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Expanded(child: PaywallVideo()),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'See when to take the job',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: Color(0xFFD6D3EE)),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '3 days free',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800, color: Night.text),
                    ),
                    Text(
                      'then ₹299 per month',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: Night.muted.withValues(alpha: 0.75)),
                    ),
                    const SizedBox(height: 22),
                    const _TrialButton(),
                    const SizedBox(height: 12),
                    Text(
                      'Renews monthly. Cancel any time in Google Play.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 10.5, color: Night.muted.withValues(alpha: 0.6)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The one thing to look at: tall gradient pill with a slow light passing over it every 5 seconds.
class _TrialButton extends StatefulWidget {
  const _TrialButton();

  @override
  State<_TrialButton> createState() => _TrialButtonState();
}

class _TrialButtonState extends State<_TrialButton> with SingleTickerProviderStateMixin {
  late final _sheen = AnimationController(vsync: this, duration: const Duration(seconds: 5));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _sheen.reset();
    } else if (!_sheen.isAnimating) {
      _sheen.repeat();
    }
  }

  @override
  void dispose() {
    _sheen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(99),
    child: Container(
      height: 68,
      decoration: const BoxDecoration(gradient: Night.glowDeep),
      child: LayoutBuilder(
        builder: (context, box) => Stack(
          alignment: Alignment.center,
          children: [
            AnimatedBuilder(
              animation: _sheen,
              builder: (context, _) {
                // Waits for 60% of the cycle, then crosses the button.
                final t = Curves.easeInOut.transform(((_sheen.value - 0.6) / 0.25).clamp(0.0, 1.0));
                return Positioned(
                  left: -100 + (box.maxWidth + 100) * t,
                  top: 0,
                  bottom: 0,
                  width: 90,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [Color(0x00FFFFFF), Color(0x55FFFFFF), Color(0x00FFFFFF)]),
                    ),
                  ),
                );
              },
            ),
            const Text(
              'Start free trial',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
            ),
          ],
        ),
      ),
    ),
  );
}
