import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/sound/noise.dart';

/// The three worlds on the Sounds tab. Each plays one kind of noise.
enum Scene {
  sleep(NoiseKind.brown),
  focus(NoiseKind.focus),
  calm(NoiseKind.calm);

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

/// A picture drawn in code for one library sound: rain, ocean, forest, fire, or a calm hillside for anything else.
class TrackArt extends StatelessWidget {
  const TrackArt(this.art, {super.key, this.child});
  final String art;
  final Widget? child;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _TrackPainter(art), child: child);
}

class _TrackPainter extends CustomPainter {
  _TrackPainter(this.art);
  final String art;

  List<Color> get _sky => switch (art) {
        'rain' => const [Color(0xFF10172B), Color(0xFF3A4A6B)],
        'ocean' => const [Color(0xFF062B4A), Color(0xFF1B7C9C)],
        'forest' => const [Color(0xFF0A2218), Color(0xFF2F6B45)],
        'fire' => const [Color(0xFF140706), Color(0xFF6B1F0C)],
        _ => const [Color(0xFF1A1B45), Color(0xFF4B6FA8)],
      };

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _sky).createShader(rect));
    final rnd = Random(art.hashCode);
    switch (art) {
      case 'rain':
        final cloud = Paint()..color = const Color(0xFF1B2440).withValues(alpha: 0.9);
        for (var i = 0; i < 6; i++) {
          canvas.drawOval(Rect.fromCenter(center: Offset(w * (0.1 + i * 0.17), h * 0.1), width: w * 0.34, height: h * 0.22), cloud);
        }
        final drop = Paint()
          ..color = const Color(0xFFBFD4FF).withValues(alpha: 0.5)
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round;
        for (var i = 0; i < 70; i++) {
          final x = rnd.nextDouble() * w, y = h * 0.15 + rnd.nextDouble() * h * 0.85, l = 8 + rnd.nextDouble() * 12;
          canvas.drawLine(Offset(x, y), Offset(x - l * 0.3, y + l), drop);
        }
      case 'ocean':
        final sun = Offset(w * 0.75, h * 0.3);
        canvas.drawCircle(sun, h * 0.16, Paint()..shader = RadialGradient(colors: [const Color(0x66FFF3C4), Colors.transparent]).createShader(Rect.fromCircle(center: sun, radius: h * 0.16)));
        canvas.drawCircle(sun, h * 0.07, Paint()..color = const Color(0xFFFFF3C4));
        for (var i = 0; i < 4; i++) {
          final base = h * (0.5 + i * 0.13);
          final p = Path()..moveTo(0, h);
          for (var x = 0.0; x <= w; x += 4) {
            p.lineTo(x, base + sin(x / w * 2 * pi * (2 + i) + i) * h * 0.035);
          }
          p
            ..lineTo(w, h)
            ..close();
          canvas.drawPath(p, Paint()..color = Color.lerp(const Color(0xFF1B7C9C), const Color(0xFF03203A), i / 3)!.withValues(alpha: 0.85));
        }
      case 'forest':
        for (var layer = 0; layer < 2; layer++) {
          final paint = Paint()..color = layer == 0 ? const Color(0xFF14402A) : const Color(0xFF082015);
          final base = h * (layer == 0 ? 0.82 : 1.0);
          for (var x = -10.0; x < w + 20; x += layer == 0 ? 26 : 34) {
            final th = h * (layer == 0 ? 0.4 : 0.55) * (0.7 + rnd.nextDouble() * 0.5);
            final tw = layer == 0 ? 30.0 : 40.0;
            canvas.drawPath(
                Path()
                  ..moveTo(x, base)
                  ..lineTo(x + tw / 2, base - th)
                  ..lineTo(x + tw, base)
                  ..close(),
                paint);
          }
        }
        for (var i = 0; i < 14; i++) {
          canvas.drawCircle(Offset(rnd.nextDouble() * w, rnd.nextDouble() * h * 0.6), 1.5, Paint()..color = const Color(0xFFE8FFB0).withValues(alpha: 0.6));
        }
      case 'fire':
        final glow = Offset(w * 0.5, h * 0.95);
        canvas.drawCircle(glow, h * 0.9, Paint()..shader = RadialGradient(colors: [const Color(0x99FF8A1F), Colors.transparent]).createShader(Rect.fromCircle(center: glow, radius: h * 0.9)));
        for (var i = 0; i < 5; i++) {
          final cx = w * (0.38 + i * 0.06), fh = h * (0.5 + 0.18 * sin(i * 1.7 + 1));
          final colour = [const Color(0xFFE5400F), const Color(0xFFFF7A1A), const Color(0xFFFFB347), const Color(0xFFFF7A1A), const Color(0xFFE5400F)][i];
          canvas.drawPath(
              Path()
                ..moveTo(cx - w * 0.06, h)
                ..quadraticBezierTo(cx - w * 0.07, h - fh * 0.5, cx, h - fh)
                ..quadraticBezierTo(cx + w * 0.07, h - fh * 0.5, cx + w * 0.06, h)
                ..close(),
              Paint()..color = colour.withValues(alpha: 0.85));
        }
        for (var i = 0; i < 18; i++) {
          canvas.drawCircle(Offset(w * (0.3 + rnd.nextDouble() * 0.4), h * (0.1 + rnd.nextDouble() * 0.6)), 1.3, Paint()..color = const Color(0xFFFFC76B).withValues(alpha: 0.8));
        }
      default:
        canvas.drawCircle(Offset(w * 0.75, h * 0.28), h * 0.1, Paint()..color = const Color(0xFFFFF3C4));
        for (var i = 0; i < 2; i++) {
          final p = Path()..moveTo(0, h);
          for (var x = 0.0; x <= w; x += 4) {
            final t = x / w * 2 * pi;
            p.lineTo(x, h * (0.72 + i * 0.12) - h * 0.08 * (sin(t * 1.3 + i * 2) * 0.6 + sin(t * 2.9 + i) * 0.4));
          }
          p
            ..lineTo(w, h)
            ..close();
          canvas.drawPath(p, Paint()..color = i == 0 ? const Color(0xFF2B4B7A) : const Color(0xFF12234A));
        }
    }
  }

  @override
  bool shouldRepaint(_TrackPainter old) => old.art != art;
}
