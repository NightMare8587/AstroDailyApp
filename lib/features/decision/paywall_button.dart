import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../auth/launch_screen.dart' show zodiacAnimatedProvider;

/// The hard paywall's buy button: taller than [DecisionButton], with a slow light passing over it every 5 seconds
/// while it can be tapped.
class PaywallButton extends ConsumerStatefulWidget {
  const PaywallButton({super.key, required this.label, required this.onTap, this.busy = false});
  final String label;
  final VoidCallback? onTap; // null: greyed out
  final bool busy;

  @override
  ConsumerState<PaywallButton> createState() => _PaywallButtonState();
}

class _PaywallButtonState extends ConsumerState<PaywallButton> with SingleTickerProviderStateMixin {
  late final _sheen = AnimationController(vsync: this, duration: const Duration(seconds: 5));

  void _runOrStop() {
    final run = widget.onTap != null && !widget.busy && ref.read(zodiacAnimatedProvider) && !MediaQuery.disableAnimationsOf(context);
    if (!run) {
      _sheen.reset();
    } else if (!_sheen.isAnimating) {
      _sheen.repeat();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _runOrStop();
  }

  @override
  void didUpdateWidget(PaywallButton old) {
    super.didUpdateWidget(old);
    _runOrStop();
  }

  @override
  void dispose() {
    _sheen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: widget.onTap == null && !widget.busy ? .45 : 1,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: Material(
            color: Colors.transparent,
            child: Ink(
              decoration: const BoxDecoration(gradient: Night.glowDeep),
              child: InkWell(
                onTap: widget.busy ? null : widget.onTap,
                child: Stack(alignment: Alignment.center, children: [
                  Positioned.fill(child: RepaintBoundary(child: CustomPaint(key: const ValueKey('hard-sheen'), painter: PaywallSheen(_sheen)))),
                  Container(
                    constraints: const BoxConstraints(minHeight: 68),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: widget.busy
                        ? const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.6, color: Colors.white))
                        : Text(
                            widget.label,
                            // Already large, so it grows less with the phone's text size.
                            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
                          ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// A 90 wide band of light. It waits off the left edge for 60% of [time], then crosses to the right.
class PaywallSheen extends CustomPainter {
  const PaywallSheen(this.time) : super(repaint: time);
  final Animation<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeInOut.transform(((time.value - .6) / .25).clamp(0.0, 1.0));
    if (t == 0 || t == 1) return;
    final band = Rect.fromLTWH(-100 + (size.width + 100) * t, 0, 90, size.height);
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRect(
        band,
        Paint()..shader = const LinearGradient(colors: [Color(0x00FFFFFF), Color(0x55FFFFFF), Color(0x00FFFFFF)]).createShader(band),
      );
  }

  @override
  bool shouldRepaint(PaywallSheen old) => old.time != time;
}
