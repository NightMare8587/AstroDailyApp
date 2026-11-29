import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/api/sky.dart';
import '../../core/theme/planet_icon.dart';
import '../../core/theme/tokens.dart';

/// The colour an event is known by: its hero card and its chip.
Color skyColor(SkyEvent e) => switch (e.kind) {
      'new_moon' => const Color(0xFF5B6CFF),
      'full_moon' => const Color(0xFFB07CFF),
      'retrograde' => Night.rose,
      'direct' => Night.teal,
      _ => Night.gold,
    };

/// A picture for an event: the Moon for a new or full moon, otherwise the planet.
class SkyGlyph extends StatelessWidget {
  const SkyGlyph(this.event, {super.key, this.size = 40});
  final SkyEvent event;
  final double size;

  @override
  Widget build(BuildContext context) =>
      event.isMoon ? MoonArt(full: event.kind == 'full_moon', size: size) : PlanetIcon(event.planet ?? 'Sun', size: size);
}

/// A drawn Moon: bright and glowing when [full], a dark disc with a thin lit rim when new.
class MoonArt extends StatelessWidget {
  const MoonArt({super.key, required this.full, this.size = 40});
  final bool full;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size, child: CustomPaint(painter: _MoonPainter(full)));
}

class _MoonPainter extends CustomPainter {
  _MoonPainter(this.full);
  final bool full;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width * .36;
    canvas.drawCircle(c, size.width * .5, Paint()..shader = RadialGradient(colors: [(full ? const Color(0xFFD9D4FF) : const Color(0xFF6C7BFF)).withValues(alpha: full ? .55 : .3), Colors.transparent]).createShader(Rect.fromCircle(center: c, radius: size.width * .5)));
    if (full) {
      canvas.drawCircle(c, r, Paint()..shader = const RadialGradient(center: Alignment(-.3, -.35), colors: [Color(0xFFFFFFFF), Color(0xFFE4E1FF), Color(0xFFB9B3E6)], stops: [0, .6, 1]).createShader(Rect.fromCircle(center: c, radius: r)));
      final crater = Paint()..color = const Color(0xFF9A94CC).withValues(alpha: .35);
      for (final (dx, dy, k) in [(-.3, -.1, .16), (.25, .2, .2), (.05, -.35, .1), (-.1, .35, .12)]) {
        canvas.drawCircle(c + Offset(dx * r, dy * r), k * r, crater);
      }
    } else {
      canvas.drawCircle(c, r, Paint()..color = const Color(0xFF0D0B26));
      canvas.drawCircle(c, r, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * .035
        ..color = const Color(0xFF8E9BFF).withValues(alpha: .8));
      // a thin lit edge at the top left
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), math.pi * .85, math.pi * .45, false, Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = size.width * .05
        ..color = Colors.white.withValues(alpha: .85));
    }
  }

  @override
  bool shouldRepaint(_MoonPainter old) => old.full != full;
}
