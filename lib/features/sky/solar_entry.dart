import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/providers.dart';
import '../../core/theme/planet_icon.dart';
import '../../core/theme/tokens.dart';
import 'solar_page.dart';

/// The way into the 3D solar system from the Sky page.
class SolarEntry extends ConsumerWidget {
  const SolarEntry({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Material(
        key: const ValueKey('solar-entry'),
        color: Night.surface,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SolarPage(source: 'sky'))),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              const Icon(Icons.public_rounded, color: Night.violet, size: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.solarTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(s.solarSubtitle, style: const TextStyle(color: Night.muted, fontSize: 12.5)),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: Night.muted),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The big card on Today: the Sun and planets on their orbits, opening the 3D view.
class SolarHomeCard extends ConsumerWidget {
  const SolarHomeCard({super.key});

  // planet, position across the art (-1..1), size
  static const _planets = [
    ('Sun', Alignment(0, 0), 56.0),
    ('Mercury', Alignment(-.34, .42), 22.0),
    ('Venus', Alignment(.3, -.5), 28.0),
    ('Mars', Alignment(.52, .46), 24.0),
    ('Jupiter', Alignment(-.66, -.42), 42.0),
    ('Saturn', Alignment(.88, -.22), 52.0),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    return Material(
      key: const ValueKey('solar-home'),
      color: Night.surface,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SolarPage(source: 'today'))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: 124,
            child: CustomPaint(
              painter: const _OrbitsPainter(),
              child: Stack(children: [
                for (final (planet, at, size) in _planets) Align(alignment: at, child: PlanetIcon(planet, size: size)),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.solarHomeTitle, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(s.solarHomeSubtitle, style: const TextStyle(color: Night.muted, fontSize: 12.5)),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: Night.muted),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _OrbitsPainter extends CustomPainter {
  const _OrbitsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Night.line;
    final center = size.center(Offset.zero);
    for (final w in const [.36, .62, .9]) {
      canvas.drawOval(Rect.fromCenter(center: center, width: size.width * w, height: size.height * (.35 + w * .65)), line);
    }
  }

  @override
  bool shouldRepaint(_OrbitsPainter oldDelegate) => false;
}
