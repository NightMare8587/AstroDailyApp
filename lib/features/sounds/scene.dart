import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/sound/noise.dart';

/// The three worlds on the Sounds tab. Each plays one kind of noise.
enum Scene {
  sleep(NoiseKind.brown),
  focus(NoiseKind.pink),
  calm(NoiseKind.white);

  const Scene(this.noise);
  final NoiseKind noise;

  List<Color> get sky => switch (this) {
        Scene.sleep => const [Color(0xFF070B2A), Color(0xFF1B1F5E)],
        Scene.focus => const [Color(0xFF0E2B22), Color(0xFF2A7A52)],
        Scene.calm => const [Color(0xFF2B1650), Color(0xFFE0734A)],
      };
  Color get ridge => switch (this) {
        Scene.sleep => const Color(0xFF0B0F3A),
        Scene.focus => const Color(0xFF0B2A1E),
        Scene.calm => const Color(0xFF241044),
      };
  Color get glow => switch (this) {
        Scene.sleep => const Color(0xFFE8EBFF),
        Scene.focus => const Color(0xFFFFF3B0),
        Scene.calm => const Color(0xFFFFC48A),
      };
}

/// A night-sky picture drawn in code: sky, stars, a moon or sun, and two ridges of hills.
class SceneArt extends StatelessWidget {
  const SceneArt(this.scene, {super.key, this.child, this.sunHeight = 0.3});
  final Scene scene;
  final double sunHeight; // how far down the moon or sun sits, as a share of the height
  final Widget? child;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _ScenePainter(scene, sunHeight), child: child);
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.scene, this.sunHeight);
  final Scene scene;
  final double sunHeight;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: scene.sky).createShader(rect));
    final rnd = Random(scene.index + 3);
    for (var i = 0; i < 40; i++) {
      canvas.drawCircle(Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height * 0.6), rnd.nextDouble() * 1.1 + 0.3,
          Paint()..color = Colors.white.withValues(alpha: 0.25 + rnd.nextDouble() * 0.5));
    }
    final c = Offset(size.width * 0.72, size.height * sunHeight);
    final r = size.shortestSide * 0.11;
    canvas.drawCircle(c, r * 2.6, Paint()..shader = RadialGradient(colors: [scene.glow.withValues(alpha: 0.35), Colors.transparent]).createShader(Rect.fromCircle(center: c, radius: r * 2.6)));
    canvas.drawCircle(c, r, Paint()..color = scene.glow);
    void ridge(double base, double amp, double phase, Color color) {
      final p = Path()..moveTo(0, size.height);
      for (var x = 0.0; x <= size.width; x += 4) {
        final t = x / size.width * 2 * pi;
        p.lineTo(x, size.height * base - amp * size.height * (sin(t * 1.3 + phase) * 0.6 + sin(t * 2.9 + phase * 2) * 0.4));
      }
      p
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(p, Paint()..color = color);
    }

    ridge(0.74, 0.07, 0.5, Color.lerp(scene.ridge, scene.sky.last, 0.35)!);
    ridge(0.86, 0.06, 2.1, scene.ridge);
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.scene != scene || old.sunHeight != sunHeight;
}
