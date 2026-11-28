import 'dart:math';

import 'package:flutter/material.dart';

import 'tokens.dart';

/// Deep indigo sky with a violet glow at the top and a fixed scatter of faint stars.
class StarryBackground extends StatelessWidget {
  const StarryBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // When the keyboard opens the screen above it gets shorter, and a sky drawn to that height would squeeze: the
    // glow and the stars would slide and bunch up. So the sky is always drawn at the height the screen has with the
    // keyboard closed (the shrunk height plus the keyboard), pinned to the top, and the extra is simply cut off.
    return LayoutBuilder(builder: (context, c) {
      // Read the keyboard from the window itself: the Scaffold has already taken it out of MediaQuery for its body.
      final view = View.of(context);
      final height = c.maxHeight + view.viewInsets.bottom / view.devicePixelRatio;
      return Stack(fit: StackFit.expand, children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: height,
          child: Stack(key: const ValueKey('sky'), fit: StackFit.expand, children: const [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Night.dusk, Night.night950],
                  stops: [0, .7],
                ),
              ),
            ),
            Positioned(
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
            IgnorePointer(child: CustomPaint(painter: _Stars())),
          ]),
        ),
        // Ink (tiles, ripples) paints on the nearest Material. Without this it would paint on one behind the sky.
        Material(type: MaterialType.transparency, child: child),
      ]);
    });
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
