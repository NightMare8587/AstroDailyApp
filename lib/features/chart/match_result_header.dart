import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/api/match.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';
import 'match_result_score.dart';

class MatchResultHeader extends StatelessWidget {
  const MatchResultHeader({
    super.key,
    required this.match,
    required this.lang,
    required this.s,
  });

  final MatchResult match;
  final String lang;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    final scores = _ScoreRing(match: match, s: s);
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          match.bandText.of(lang),
          key: const ValueKey('match-band'),
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            height: 1.13,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              match.a.isYou ? s.matchYou : match.a.label,
              style: const TextStyle(fontSize: 16),
            ),
            const Icon(Icons.favorite_rounded, color: Night.rose, size: 15),
            Text(
              match.b.isYou ? s.matchYou : match.b.label,
              style: const TextStyle(fontSize: 16),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${match.a.moonSign.name.of(lang)} · ${match.b.moonSign.name.of(lang)}',
          style: const TextStyle(color: Night.muted, fontSize: 12),
        ),
      ],
    );

    return Container(
      key: const ValueKey('match-header'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Night.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Night.line),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth <
              MediaQuery.textScalerOf(context).scale(230)) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: scores),
                const SizedBox(height: 12),
                details,
              ],
            );
          }
          return Row(
            children: [
              scores,
              const SizedBox(width: 20),
              Expanded(child: details),
            ],
          );
        },
      ),
    );
  }
}

class _ScoreRing extends StatelessWidget {
  const _ScoreRing({required this.match, required this.s});
  final MatchResult match;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    const diameter = 116.0;
    return SizedBox.square(
      dimension: diameter,
      child: CustomPaint(
        painter: _RingPainter(matchFraction(match.total, match.max)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  matchPoints(match.total),
                  key: const ValueKey('match-total'),
                  style: const TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.w800,
                    height: 1.04,
                  ),
                ),
                Text(
                  s.matchOutOf.replaceFirst('{max}', '${match.max}'),
                  style: const TextStyle(fontSize: 12, color: Night.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.fraction);
  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final ring = rect.deflate(6);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..color = Night.surfaceRaised;
    canvas.drawOval(ring, paint);
    if (fraction <= 0) return;
    paint.shader = const SweepGradient(
      colors: [Night.pink, Night.violet, Night.cyan],
      transform: GradientRotation(-math.pi / 2),
    ).createShader(rect);
    canvas.drawArc(ring, -math.pi / 2, math.pi * 2 * fraction, false, paint);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.fraction != fraction;
}
