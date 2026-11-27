import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/api/models.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';

class ScoreRing extends StatelessWidget {
  const ScoreRing({super.key, required this.score, required this.label});
  final int score; // 1..5
  final String label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 108,
      height: 108,
      child: CustomPaint(
        painter: _RingPainter(score / 5),
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('$score', style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, height: 1)),
            const SizedBox(height: 3),
            Text(label, style: const TextStyle(fontSize: 9.5, color: Night.muted, fontWeight: FontWeight.w700, letterSpacing: .6)),
          ]),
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
    final inner = rect.deflate(8);
    final glow = Paint()
      ..color = const Color(0x597B5CFF)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
    canvas.drawCircle(rect.center, inner.width / 2, glow);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..color = Colors.white.withValues(alpha: .1);
    canvas.drawArc(inner, 0, math.pi * 2, false, track);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: math.pi * 1.5,
        colors: [Night.cyan, Color(0xFF7B5CFF), Night.pink],
        transform: GradientRotation(-math.pi / 2),
      ).createShader(rect);
    canvas.drawArc(inner, -math.pi / 2, math.pi * 2 * fraction, false, arc);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.fraction != fraction;
}

class AreaBars extends StatelessWidget {
  const AreaBars({super.key, required this.areas, required this.lang});
  final List<Area> areas;
  final String lang;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      for (final a in areas)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            SizedBox(
              width: 132,
              child: Text(a.name.of(lang), style: const TextStyle(color: Night.muted, fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: Stack(children: [
                  Container(height: 6, color: Colors.white.withValues(alpha: .09)),
                  FractionallySizedBox(
                    widthFactor: (a.score / 5).clamp(0.0, 1.0),
                    child: Container(height: 6, color: Night.areaColor(a.key)),
                  ),
                ]),
              ),
            ),
            SizedBox(
              width: 30,
              child: Text('${a.score}', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            ),
          ]),
        ),
    ]);
  }
}

class SuggestionCard extends StatelessWidget {
  const SuggestionCard({super.key, required this.title, required this.color, required this.items});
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
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title.toUpperCase(), style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
        const SizedBox(height: 8),
        for (final s in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(s.display, style: const TextStyle(fontSize: 14, height: 1.5)),
          ),
      ]),
    );
  }
}

class TimeTile extends StatelessWidget {
  const TimeTile({super.key, required this.caption, required this.window, required this.color});
  final String caption;
  final TimeWindow window;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Night.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: .4)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(caption, style: const TextStyle(color: Night.muted, fontSize: 11.5)),
        const SizedBox(height: 2),
        Text(window.range, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()])),
        Text(window.label, style: const TextStyle(color: Night.muted, fontSize: 11.5)),
      ]),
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
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(k, style: const TextStyle(color: Night.muted, fontSize: 11.5)),
            const SizedBox(height: 2),
            Text(v, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700), maxLines: 2),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: Night.line)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        cell(s.tithi, p.tithi.of(l)),
        cell(s.nakshatra, p.nakshatra.of(l)),
        cell(s.yoga, p.yoga.of(l)),
      ]),
    );
  }
}
