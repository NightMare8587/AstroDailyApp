import 'package:flutter/material.dart';

import '../../core/discovery/discovery_rules.dart';
import '../../core/discovery/discovery_service.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';
import 'today_style.dart';

/// Light speech bubble anchored above the Ask bar's Dhruv avatar on Today.
class DhruvBubble extends StatelessWidget {
  const DhruvBubble({
    super.key,
    required this.pick,
    required this.s,
    required this.onShowMe,
    required this.onDismiss,
  });

  final DiscoveryBubblePick pick;
  final Strings s;
  final VoidCallback onShowMe;
  final VoidCallback onDismiss;

  static const _surface = Color(0xFFF4F3FF);
  static const _ink = Color(0xFF0A0924);
  static const _subInk = Color(0xFF47446E);
  static const _premiumInk = Color(0xFF5642C5);

  @override
  Widget build(BuildContext context) {
    final copy = discoveryBubbleCopy(s, pick);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, 4),
      child: Column(
        key: ValueKey('dhruv-bubble-${pick.feature}'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x55000000),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  copy.title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  copy.body,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: _subInk,
                    height: 1.35,
                  ),
                ),
                if (copy.premiumNote != null) ...[
                  const SizedBox(height: 6),
                  Row(
                    key: const ValueKey('bubble-premium-note'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.lock_outline_rounded, size: 13, color: _premiumInk),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          copy.premiumNote!,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _premiumInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    FilledButton(
                      key: const ValueKey('bubble-show-me'),
                      onPressed: onShowMe,
                      style: FilledButton.styleFrom(
                        backgroundColor: Night.violet,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                        minimumSize: const Size(0, 34),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
                      ),
                      child: Text(
                        s.showMe,
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 10),
                    TextButton(
                      key: const ValueKey('bubble-not-now'),
                      onPressed: onDismiss,
                      style: TextButton.styleFrom(
                        foregroundColor: _subInk,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        minimumSize: const Size(0, 34),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        s.notNow,
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Tail centered above the Dhruv avatar inside the AskBar below.
          Padding(
            padding: const EdgeInsets.only(left: 20),
            child: CustomPaint(
              size: const Size(16, 8),
              painter: const _TailPainter(_surface),
            ),
          ),
        ],
      ),
    );
  }
}

class _TailPainter extends CustomPainter {
  const _TailPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width * 0.45, size.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _TailPainter old) => old.color != color;
}
