import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

/// Photographs (public domain, see assets/planets/ATTRIBUTION.md) for the bodies that have one. The nodes (Rahu and
/// Ketu) are shadow points, not bodies, and the Lagna is a point on the horizon: they stay painted.
const planetArt = <String, String>{
  'Sun': 'assets/planets/sun.jpg',
  'Moon': 'assets/planets/moon.jpg',
  'Mercury': 'assets/planets/mercury.jpg',
  'Venus': 'assets/planets/venus.jpg',
  'Mars': 'assets/planets/mars.jpg',
  'Jupiter': 'assets/planets/jupiter.jpg',
  'Saturn': 'assets/planets/saturn.png',
};

/// Saturn's picture includes its rings, so it is shown whole; the others are round pictures of a disk.
bool _wholePicture(String planet) => planet == 'Saturn';

/// The nine planets and the Lagna: a real picture of the body where there is one, otherwise a painted sphere (a lit ball
/// with a few soft bands and a glow, each in its own colour). Drawn in code or from small bundled pictures, so they stay
/// sharp at any size. Unknown keys draw a plain grey ball.
class PlanetIcon extends StatelessWidget {
  const PlanetIcon(this.planet, {super.key, this.size = 48});

  /// Sun, Moon, Mars, Mercury, Jupiter, Venus, Saturn, Rahu, Ketu, or Lagna.
  final String planet;
  final double size;

  @override
  Widget build(BuildContext context) {
    final art = planetArt[planet];
    final painted = SizedBox(width: size, height: size, child: CustomPaint(painter: PlanetPainter(planet)));
    if (art == null) return painted;
    final d = size * (_wholePicture(planet) ? .96 : .76);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, children: [
        CustomPaint(size: Size(size, size), painter: PlanetPainter(planet, glowOnly: true)),
        SizedBox(
          width: d,
          height: d,
          child: _wholePicture(planet)
              ? Image.asset(art, fit: BoxFit.contain, cacheWidth: 256, errorBuilder: (_, _, _) => painted)
              : ClipOval(child: Image.asset(art, fit: BoxFit.cover, cacheWidth: 256, errorBuilder: (_, _, _) => painted)),
        ),
      ]),
    );
  }
}

final _artCache = <String, Future<ui.Image?>>{};

/// The picture for a body as an image to draw on a canvas (the home-screen widget pictures are drawn that way). Null when
/// there is none or it cannot be read; then the painted sphere is used.
Future<ui.Image?> loadPlanetArt(String planet) {
  final path = planetArt[planet];
  if (path == null) return Future.value(null);
  return _artCache.putIfAbsent(planet, () async {
    try {
      final data = await rootBundle.load(path);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(), targetWidth: 512);
      return (await codec.getNextFrame()).image;
    } catch (_) {
      return null;
    }
  });
}

/// Draws the planet into [size] on a canvas: its picture when [art] is given, else the painted sphere.
void paintPlanet(Canvas canvas, Size size, String planet, ui.Image? art) {
  if (art == null) return PlanetPainter(planet).paint(canvas, size);
  PlanetPainter(planet, glowOnly: true).paint(canvas, size);
  final d = size.shortestSide * (_wholePicture(planet) ? .96 : .76);
  final dst = Rect.fromCenter(center: Offset(size.width / 2, size.height / 2), width: d, height: d);
  final src = Rect.fromLTWH(0, 0, art.width.toDouble(), art.height.toDouble());
  canvas.save();
  if (!_wholePicture(planet)) canvas.clipPath(Path()..addOval(dst));
  canvas.drawImageRect(art, src, dst, Paint()..filterQuality = FilterQuality.medium);
  canvas.restore();
}

class _Look {
  const _Look({required this.light, required this.mid, required this.dark, required this.glow, this.bands = const [], this.craters = false, this.ring = false, this.spot = false, this.smoke = false, this.rays = false});
  final Color light, mid, dark, glow;
  final List<Color> bands;
  final bool craters, ring, spot, smoke, rays;
}

const _looks = <String, _Look>{
  'Sun': _Look(light: Color(0xFFFFF1B0), mid: Color(0xFFFFB02E), dark: Color(0xFFE8631A), glow: Color(0xFFFFB02E), rays: true, bands: [Color(0x33FFFFFF)]),
  'Moon': _Look(light: Color(0xFFFFFFFF), mid: Color(0xFFE6E1D3), dark: Color(0xFF9C97A8), glow: Color(0xFFCFCBE8), craters: true),
  'Mars': _Look(light: Color(0xFFFF9A6B), mid: Color(0xFFE0502F), dark: Color(0xFF8E2218), glow: Color(0xFFFF6A45), bands: [Color(0x33B02A15), Color(0x22FFC0A0)]),
  'Mercury': _Look(light: Color(0xFFE9DCCB), mid: Color(0xFFA89A8C), dark: Color(0xFF5B5260), glow: Color(0xFFBFB2D6), craters: true),
  'Jupiter': _Look(light: Color(0xFFFFE6C2), mid: Color(0xFFE2A765), dark: Color(0xFF8A5A3A), glow: Color(0xFFF0B070), bands: [Color(0x55B5703D), Color(0x44FFF2DC), Color(0x55A5582F)], spot: true),
  'Venus': _Look(light: Color(0xFFFFE9F3), mid: Color(0xFFF08AB4), dark: Color(0xFF9B4E86), glow: Color(0xFFF59AC8), bands: [Color(0x55FFFFFF), Color(0x33C0407F)]),
  'Saturn': _Look(light: Color(0xFFFFF0C4), mid: Color(0xFFD9B26A), dark: Color(0xFF7C6140), glow: Color(0xFFE8C77C), bands: [Color(0x33FFFFFF), Color(0x337A5A2C)], ring: true),
  'Rahu': _Look(light: Color(0xFF8E7BFF), mid: Color(0xFF3B2A8F), dark: Color(0xFF0E0A2B), glow: Color(0xFF7B5CFF), smoke: true),
  'Ketu': _Look(light: Color(0xFFFFB38A), mid: Color(0xFF8A3E3A), dark: Color(0xFF1B0F1E), glow: Color(0xFFFF8A5B), smoke: true),
};

class PlanetPainter extends CustomPainter {
  const PlanetPainter(this.planet, {this.glowOnly = false});
  final String planet;
  final bool glowOnly; // just the glow (a picture is drawn on top)

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = Offset(size.width / 2, size.height / 2);
    if (planet == 'Lagna') return _lagna(canvas, c, s);
    final look = _looks[planet] ?? const _Look(light: Color(0xFFD8D6E8), mid: Color(0xFF8E8BA8), dark: Color(0xFF3F3C5C), glow: Color(0xFF8E8BA8));
    // Saturn's ball is smaller so its ring fits in the same square.
    final r = (look.ring ? .30 : .38) * s;

    // Glow behind the ball.
    canvas.drawCircle(c, r * 1.35, Paint()..color = look.glow.withValues(alpha: .28)..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .10));
    if (glowOnly) return;
    if (look.rays) {
      final p = Paint()..color = look.glow.withValues(alpha: .35)..strokeWidth = s * .035..strokeCap = StrokeCap.round;
      for (var i = 0; i < 12; i++) {
        final a = i * math.pi / 6;
        canvas.drawLine(c + Offset(math.cos(a), math.sin(a)) * (r * 1.22), c + Offset(math.cos(a), math.sin(a)) * (r * (i.isEven ? 1.52 : 1.38)), p);
      }
    }

    // Back half of Saturn's ring.
    if (look.ring) _ring(canvas, c, r, look, back: true);

    // The ball: lit from the top left.
    final ball = Rect.fromCircle(center: c, radius: r);
    canvas.save();
    canvas.clipPath(Path()..addOval(ball));
    canvas.drawRect(
      ball,
      Paint()..shader = RadialGradient(center: const Alignment(-.4, -.45), radius: 1.05, colors: [look.light, look.mid, look.dark], stops: const [0, .5, 1]).createShader(ball),
    );
    // Soft cloud bands: wavy, blurred strokes across the ball (no hard edges).
    for (var i = 0; i < look.bands.length; i++) {
      final n = look.bands.length;
      final y = c.dy + r * (n == 1 ? -.15 : -.5 + i * (1.0 / (n - 1)));
      final path = Path()..moveTo(c.dx - r * 1.1, y);
      for (var x = 1; x <= 10; x++) {
        path.lineTo(c.dx - r * 1.1 + x * (2.2 * r / 10), y + math.sin(x * .9 + i * 1.7) * r * .09);
      }
      canvas.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = r * .30..strokeCap = StrokeCap.round..color = look.bands[i]..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .10));
    }
    if (look.spot) canvas.drawOval(Rect.fromCenter(center: c + Offset(r * .22, r * .30), width: r * .42, height: r * .26), Paint()..color = const Color(0x99B5452B));
    if (look.craters) {
      final crater = Paint()..color = const Color(0xFF000000).withValues(alpha: .14);
      for (final (dx, dy, k) in const [(-.35, -.1, .20), (.30, .28, .26), (.10, -.45, .13), (-.15, .45, .15), (.48, -.18, .10)]) {
        canvas.drawCircle(c + Offset(dx * r, dy * r), k * r, crater);
        canvas.drawCircle(c + Offset(dx * r - k * r * .15, dy * r - k * r * .15), k * r * .78, Paint()..color = Colors.white.withValues(alpha: .10));
      }
    }
    if (look.smoke) {
      // A node is a shadow point, not a solid ball: soft swirls and a bright rim on one side.
      final sw = Paint()..style = PaintingStyle.stroke..strokeWidth = r * .16..strokeCap = StrokeCap.round..color = look.light.withValues(alpha: .25)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .07);
      canvas.drawPath(Path()..moveTo(c.dx - r * .7, c.dy + r * .1)..quadraticBezierTo(c.dx - r * .1, c.dy - r * .55, c.dx + r * .6, c.dy - r * .1), sw);
      canvas.drawPath(Path()..moveTo(c.dx - r * .5, c.dy + r * .55)..quadraticBezierTo(c.dx + r * .1, c.dy + r * .05, c.dx + r * .7, c.dy + r * .4), sw);
    }
    // Night side, so it reads as a sphere.
    canvas.drawRect(
      ball,
      Paint()..shader = RadialGradient(center: const Alignment(.55, .6), radius: .95, colors: [Colors.transparent, const Color(0xFF05040F).withValues(alpha: planet == 'Moon' || planet == 'Sun' ? .22 : .38)], stops: const [.45, 1]).createShader(ball),
    );
    // Small highlight.
    canvas.drawCircle(c + Offset(-r * .42, -r * .48), r * .16, Paint()..color = Colors.white.withValues(alpha: .35)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .10));
    canvas.restore();
    canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..strokeWidth = s * .012..color = Colors.white.withValues(alpha: .18));

    if (look.ring) _ring(canvas, c, r, look, back: false);
  }

  void _ring(Canvas canvas, Offset c, double r, _Look look, {required bool back}) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(-.35);
    final rect = Rect.fromCenter(center: Offset.zero, width: r * 3.1, height: r * .95);
    // The far half is hidden behind the ball by drawing only the upper arc first, then the lower arc over it.
    final p = Paint()..style = PaintingStyle.stroke..strokeWidth = r * .22..color = look.light.withValues(alpha: back ? .55 : .9);
    canvas.drawArc(rect, back ? math.pi : 0, math.pi, false, p);
    canvas.drawArc(rect.deflate(r * .17), back ? math.pi : 0, math.pi, false, Paint()..style = PaintingStyle.stroke..strokeWidth = r * .08..color = look.dark.withValues(alpha: back ? .35 : .5));
    canvas.restore();
  }

  void _lagna(Canvas canvas, Offset c, double s) {
    // The rising point: half a sun just over the horizon, with a glow.
    final r = s * .30;
    final base = Offset(c.dx, c.dy + s * .10);
    canvas.drawCircle(base, r * 1.5, Paint()..color = const Color(0xFF7B5CFF).withValues(alpha: .30)..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .10));
    final ball = Rect.fromCircle(center: base, radius: r);
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, s, base.dy));
    canvas.drawCircle(base, r, Paint()..shader = RadialGradient(center: const Alignment(-.3, -.5), radius: 1.1, colors: const [Color(0xFFFFF1B0), Color(0xFFFFA24A), Color(0xFFE5532D)], stops: const [0, .55, 1]).createShader(ball));
    canvas.restore();
    final line = Paint()..strokeWidth = s * .035..strokeCap = StrokeCap.round..color = Colors.white.withValues(alpha: .55);
    canvas.drawLine(Offset(c.dx - s * .36, base.dy), Offset(c.dx + s * .36, base.dy), line);
    final ray = Paint()..strokeWidth = s * .03..strokeCap = StrokeCap.round..color = const Color(0xFFFFC46B).withValues(alpha: .7);
    for (final a in const [-2.2, -1.57, -.94]) {
      canvas.drawLine(base + Offset(math.cos(a), math.sin(a)) * (r * 1.25), base + Offset(math.cos(a), math.sin(a)) * (r * 1.6), ray);
    }
    canvas.drawLine(Offset(c.dx - s * .22, base.dy + s * .12), Offset(c.dx + s * .22, base.dy + s * .12), line..color = Colors.white.withValues(alpha: .25));
  }

  @override
  bool shouldRepaint(PlanetPainter old) => old.planet != planet || old.glowOnly != glowOnly;
}
