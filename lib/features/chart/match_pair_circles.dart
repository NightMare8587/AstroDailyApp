import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../auth/launch_screen.dart' show ZodiacRow;

/// Shared hero circles: user's Moon-sign glyph (or neutral person icon), heart,
/// and either a dashed "?" circle or the other person's initial once typed.
class MatchPairCircles extends StatelessWidget {
  const MatchPairCircles({
    super.key,
    required this.mySign,
    this.themInitial,
    this.youLabel,
    this.themLabel,
    this.circleSize = 74,
  });

  final int? mySign;
  final String? themInitial;
  final String? youLabel;
  final String? themLabel;
  final double circleSize;

  @override
  Widget build(BuildContext context) {
    final validSign = mySign != null && mySign! >= 1 && mySign! <= 12;
    final initial = themInitial?.trim();
    final hasInitial = initial != null && initial.isNotEmpty;

    Widget circleWithLabel(Widget circle, String? caption, Color captionColor, FontWeight weight) {
      if (caption == null) return circle;
      return Column(
        children: [
          circle,
          const SizedBox(height: 6),
          Text(
            caption,
            style: TextStyle(fontSize: 13, fontWeight: weight, color: captionColor),
          ),
        ],
      );
    }

    final leftCircle = Container(
      width: circleSize,
      height: circleSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Night.surfaceRaised,
        border: Border.all(color: Night.violet, width: 2),
      ),
      alignment: Alignment.center,
      child: validSign
          ? Text(
              ZodiacRow.glyphs[mySign! - 1],
              key: const ValueKey('match-hero-you-glyph'),
              style: TextStyle(
                fontFamily: 'ZodiacSymbols',
                fontSize: circleSize * 0.46,
                height: 1.3,
                color: Colors.white,
              ),
            )
          : Icon(
              Icons.person_outline_rounded,
              key: const ValueKey('match-hero-you-fallback'),
              size: circleSize * 0.41,
              color: Colors.white70,
            ),
    );

    final rightCircle = hasInitial
        ? Container(
            key: const ValueKey('match-hero-them'),
            width: circleSize,
            height: circleSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Night.surfaceRaised,
              border: Border.all(color: Night.rose, width: 2),
            ),
            alignment: Alignment.center,
            child: Text(
              initial,
              key: const ValueKey('match-hero-them-initial'),
              style: TextStyle(
                fontSize: circleSize * 0.4,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          )
        : SizedBox(
            width: circleSize,
            height: circleSize,
            child: CustomPaint(
              key: const ValueKey('match-hero-them'),
              painter: _DashedCirclePainter(color: Night.muted.withValues(alpha: .7)),
              child: Center(
                child: Text(
                  '?',
                  style: TextStyle(
                    fontSize: circleSize * 0.38,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFFB6B1DA),
                  ),
                ),
              ),
            ),
          );

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        circleWithLabel(leftCircle, youLabel, Night.text, FontWeight.w700),
        Padding(
          padding: EdgeInsets.only(top: (circleSize - 22) / 2, left: 16, right: 16),
          child: const Icon(Icons.favorite_rounded, color: Night.rose, size: 22),
        ),
        circleWithLabel(rightCircle, themLabel, Night.muted, FontWeight.w600),
      ],
    );
  }
}

class _DashedCirclePainter extends CustomPainter {
  const _DashedCirclePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final radius = (math.min(size.width, size.height) - 2) / 2;
    final center = size.center(Offset.zero);
    const dashes = 28;
    const step = (2 * math.pi) / dashes;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        i * step,
        step * 0.55,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCirclePainter old) => old.color != color;
}
