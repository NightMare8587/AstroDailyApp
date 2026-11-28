import 'dart:math';

import 'package:flutter/material.dart';

import 'tokens.dart';

/// Deep indigo sky with a violet glow at the top and a fixed scatter of faint stars.
class StarryBackground extends StatelessWidget {
  const StarryBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(fit: StackFit.expand, children: [
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Night.dusk, Night.night950],
            stops: [0, .7],
          ),
        ),
      ),
      const Positioned(
        top: -160,
        right: -120,
        child: SizedBox(
          width: 520,
          height: 420,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(colors: [Night.violetGlow, Color(0x003A2B93)]),
            ),
          ),
        ),
      ),
      const IgnorePointer(child: CustomPaint(painter: _Stars())),
      // Ink (tiles, ripples) paints on the nearest Material. Without this it would paint on one behind the sky.
      Material(type: MaterialType.transparency, child: child),
    ]);
  }
}

class _Stars extends CustomPainter {
  const _Stars();

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = Random(7); // fixed seed: the sky never twinkles into a different shape
    final paint = Paint();
    for (var i = 0; i < 70; i++) {
      paint.color = Colors.white.withValues(alpha: .15 + rnd.nextDouble() * .4);
      canvas.drawCircle(
        Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height),
        .5 + rnd.nextDouble() * 1.1,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
