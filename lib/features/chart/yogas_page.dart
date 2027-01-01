import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/chat.dart';
import '../../core/api/kundli.dart';
import '../../core/i18n/strings.dart';
import '../../core/i18n/open_start_strings.dart';
import '../../core/theme/planet_icon.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../ask/open_dhruv.dart';
import '../feature_open.dart';
import '../today/today_style.dart';
import '../premium/premium_hint.dart';
import 'chart_lock.dart' show isFreeAccount;
import 'dasha_page.dart';

/// The yogas, doshas and phases that are present in the chart, each with what it is read as.
class YogasPage extends ConsumerWidget {
  const YogasPage({super.key, required this.kundli, required this.lang, required this.s});
  final Kundli kundli;
  final String lang;
  final Strings s;

  KPeriod? _dashaTarget() {
    final current = kundli.dasha.mahadasha;
    if (current == null) return kundli.dasha.mahadashas.firstOrNull;
    return kundli.dasha.mahadashas.firstWhere(
      (m) => m.start == current.start,
      orElse: () => current,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final free = isFreeAccount(ref);
    String kind(String k) => switch (k) { 'dosha' => s.yogaKindDosha, 'phase' => s.yogaKindPhase, _ => s.yogaKindYoga };
    final targetPeriod = _dashaTarget();
    return StarryScaffold(
      title: Text(s.yogasTitle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
      body: kundli.yogas.isEmpty
          ? LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: math.max(0, constraints.maxHeight - 36)),
                  child: Center(
                    child: ConstrainedBox(
                      key: const ValueKey('yogas-none'),
                      constraints: const BoxConstraints(maxWidth: 400),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const _PlanetRing(),
                          const SizedBox(height: 22),
                          Text(
                            s.yogasEmptyTitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: Night.text,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            s.yogasEmptyLine,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w400,
                              color: Night.muted,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 24),
                          GlowButton(
                            key: const ValueKey('yogas-ask-chart'),
                            label: s.yogasAskChart,
                            fontWeight: FontWeight.w600,
                            onTap: () => openDhruvTopic(
                              context,
                              AskTopic(
                                source: 'chart',
                                label: s.yogasTitle,
                                note: 'None of the common yogas or doshas appear in this chart.',
                                starters: s.askStarters('chart'),
                              ),
                            ),
                          ),
                          if (targetPeriod != null) ...[
                            const SizedBox(height: 10),
                            InkWell(
                              key: const ValueKey('yogas-see-dasha'),
                              onTap: () => openFeature(
                                context,
                                'dasha',
                                (_) => DashaPeriodPage(period: targetPeriod, lang: lang, s: s),
                              ),
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                child: Text(
                                  s.yogasSeeDasha,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: Night.violet,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            )
          : ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
              for (final y in free ? kundli.yogas.take(1) : kundli.yogas)
                Container(
                  key: ValueKey('yoga-${y.key}'),
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: Night.line)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      SizedBox(
                        width: y.planets.length * 22.0 + 12,
                        height: 34,
                        child: Stack(children: [for (final (i, p) in y.planets.indexed) Positioned(left: i * 22.0, child: PlanetIcon(p, size: 34))]),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(y.name.of(lang), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                          Text(kind(y.kind), style: const TextStyle(fontSize: 12, color: Night.gold, fontWeight: FontWeight.w700)),
                        ]),
                      ),
                    ]),
                    const SizedBox(height: 10),
                    Text(y.text.of(lang), style: const TextStyle(fontSize: 14, height: 1.55, color: Night.muted)),
                  ]),
                ),
              if (free && kundli.yogas.length > 1)
                PremiumHint(label: s.yogasHint(kundli.yogas.length - 1), source: 'yogas'),
            ]),
    );
  }
}

class _PlanetRing extends StatelessWidget {
  const _PlanetRing();

  static const _planets = ['Sun', 'Moon', 'Mars', 'Mercury', 'Jupiter', 'Venus', 'Saturn'];

  @override
  Widget build(BuildContext context) {
    const boxSize = 112.0;
    const radius = 41.0;
    const iconSize = 24.0;
    return SizedBox(
      width: boxSize,
      height: boxSize,
      child: CustomPaint(
        painter: _RingTrackPainter(),
        child: Stack(
          children: [
            for (final (i, planet) in _planets.indexed)
              Positioned(
                left: boxSize / 2 + radius * math.cos(-math.pi / 2 + 2 * math.pi * i / _planets.length) - iconSize / 2,
                top: boxSize / 2 + radius * math.sin(-math.pi / 2 + 2 * math.pi * i / _planets.length) - iconSize / 2,
                child: PlanetIcon(planet, size: iconSize),
              ),
          ],
        ),
      ),
    );
  }
}

class _RingTrackPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Night.line;
    canvas.drawCircle(size.center(Offset.zero), 41, paint);
  }

  @override
  bool shouldRepaint(covariant _RingTrackPainter oldDelegate) => false;
}
