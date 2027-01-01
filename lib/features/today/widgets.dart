import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/api/models.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/ring_gradient.dart';
import '../../core/theme/tokens.dart';
import 'why_button.dart';

class ScoreRing extends StatelessWidget {
  const ScoreRing({
    super.key,
    required this.score,
    required this.label,
    this.inlineLabel,
    this.size = 108,
    this.labelSize,
  });
  final int score; // 1..5
  final String label;
  final String? inlineLabel; // e.g. 4/5 at large text instead of a ring label
  final double size; // 108 on the day card; the Today hero uses a smaller one
  final double?
  labelSize; // the caption under the number; scales with the ring unless set

  @override
  Widget build(BuildContext context) {
    final k = size / 108; // everything inside scales with the ring
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(score / 5, k),
        child: Padding(
          padding: EdgeInsets.all(16 * k),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: MediaQuery.textScalerOf(context).scale(10) > 14 &&
                    inlineLabel != null
                ? Text(
                    inlineLabel!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22 * k,
                      fontWeight: FontWeight.w800,
                      height: 1.05,
                    ),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$score',
                        style: TextStyle(
                          fontSize: 32 * k,
                          fontWeight: FontWeight.w800,
                          height: 1,
                        ),
                      ),
                      SizedBox(height: 3 * k),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: labelSize ?? 9.5 * k,
                          color: Night.muted,
                          fontWeight: FontWeight.w700,
                          letterSpacing: .6 * k,
                        ),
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
  _RingPainter(this.fraction, this.k);
  final double fraction;
  final double k;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final stroke = 9 * k;
    final inner = rect.deflate(8 * k);
    final glow = Paint()
      ..color = const Color(0x597B5CFF)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 14 * k);
    canvas.drawCircle(rect.center, inner.width / 2, glow);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = Colors.white.withValues(alpha: .1);
    canvas.drawArc(inner, 0, math.pi * 2, false, track);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = scoreRingGradient(
        radius: inner.width / 2,
        strokeWidth: stroke,
        sweep: math.pi * 2 * fraction,
      ).createShader(rect);
    canvas.drawArc(inner, -math.pi / 2, math.pi * 2 * fraction, false, arc);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.fraction != fraction || old.k != k;
}

class AreaBars extends StatelessWidget {
  const AreaBars({super.key, required this.areas, required this.lang});
  final List<Area> areas;
  final String lang;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final a in areas)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 132,
                  child: Text(
                    a.name.of(lang),
                    style: const TextStyle(color: Night.muted, fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: Stack(
                      children: [
                        Container(
                          height: 6,
                          color: Colors.white.withValues(alpha: .09),
                        ),
                        FractionallySizedBox(
                          widthFactor: (a.score / 5).clamp(0.0, 1.0),
                          child: Container(
                            height: 6,
                            color: Night.areaColor(a.key),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  width: 30,
                  child: Text(
                    '${a.score}',
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class SuggestionCard extends StatelessWidget {
  const SuggestionCard({
    super.key,
    required this.title,
    required this.color,
    required this.items,
  });
  final String title;
  final Color color;
  final List<Suggestion> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Night.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Night.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 8),
          for (final s in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                s.display,
                style: const TextStyle(fontSize: 14, height: 1.5),
              ),
            ),
        ],
      ),
    );
  }
}

class TimeTile extends StatelessWidget {
  const TimeTile({
    super.key,
    required this.caption,
    required this.window,
    required this.color,
    required this.s,
    required this.date,
  });
  final String caption;
  final TimeWindow window;
  final Color color;
  final Strings s;
  final String date;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Night.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: .4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            caption,
            style: const TextStyle(color: Night.muted, fontSize: 11.5),
          ),
          const SizedBox(height: 2),
          Text(
            window.range,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            window.label,
            style: const TextStyle(color: Night.muted, fontSize: 11.5),
          ),
          WhyButton.dayWindow(
            s: s,
            source: 'calendar',
            date: date,
            window: window,
          ),
        ],
      ),
    );
  }
}

class PanchangRow extends StatelessWidget {
  const PanchangRow({super.key, required this.p, required this.s});
  final PanchangBrief p;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    final l = s.lang;
    Widget cell(String k, String v) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(k, style: const TextStyle(color: Night.muted, fontSize: 11.5)),
          const SizedBox(height: 2),
          Text(
            v,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
            maxLines: 2,
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Night.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Night.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          cell(s.tithi, p.tithi.of(l)),
          cell(s.nakshatra, p.nakshatra.of(l)),
          cell(s.yoga, p.yoga.of(l)),
        ],
      ),
    );
  }
}
