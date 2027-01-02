import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/api/fasts.dart';
import '../../core/theme/tokens.dart';

class FastMoon extends StatelessWidget {
  const FastMoon({super.key, required this.fast, required this.size});

  final FastDay fast;
  final double size;

  @override
  Widget build(BuildContext context) {
    final waxing = fast.paksha == 'shukla';
    final lunarDay = switch (fast.kind) {
      'ekadashi' => waxing ? 11 : 26,
      'pradosh' => waxing ? 13 : 28,
      'sankashti' => 19,
      _ => 15,
    };
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _FastMoonPainter(lunarDay)),
    );
  }
}

class _FastMoonPainter extends CustomPainter {
  const _FastMoonPainter(this.day);
  final int day;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final disc = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(center, radius, Paint()..color = Night.surfaceRaised);

    final waxing = day <= 15;
    final phase = math.cos(day * math.pi / 15);
    final edge = Rect.fromCenter(
      center: center,
      width: 2 * radius * phase.abs(),
      height: 2 * radius,
    );
    final outerAngle = waxing ? -math.pi / 2 : math.pi / 2;
    final lit = Path()..arcTo(disc, outerAngle, math.pi, true);
    final edgeAngle = outerAngle + math.pi;
    lit.arcTo(edge, edgeAngle, phase < 0 ? math.pi : -math.pi, false);
    lit.close();
    canvas.drawPath(
      lit,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.3, -.35),
          colors: [Night.text, Night.gold],
        ).createShader(disc),
    );
  }

  @override
  bool shouldRepaint(_FastMoonPainter oldDelegate) => day != oldDelegate.day;
}
