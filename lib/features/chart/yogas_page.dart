import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/kundli.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/planet_icon.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import 'chart_lock.dart';

/// The yogas, doshas and phases that are present in the chart, each with what it is read as.
class YogasPage extends ConsumerWidget {
  const YogasPage({super.key, required this.kundli, required this.lang, required this.s});
  final Kundli kundli;
  final String lang;
  final Strings s;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final free = isFreeAccount(ref);
    String kind(String k) => switch (k) { 'dosha' => s.yogaKindDosha, 'phase' => s.yogaKindPhase, _ => s.yogaKindYoga };
    return Scaffold(
      backgroundColor: Night.night950,
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, title: Text(s.yogasTitle)),
      body: StarryBackground(
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
            if (kundli.yogas.isEmpty)
              Text(s.yogasNone, key: const ValueKey('yogas-none'), style: const TextStyle(color: Night.muted, height: 1.5)),
            for (final (i, y) in kundli.yogas.indexed)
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
                  if (free && i > 0) PeekLock(feature: 'yogas', text: y.text.of(lang), cta: s.chYogaLock) else Text(y.text.of(lang), style: const TextStyle(fontSize: 14, height: 1.55, color: Night.muted)),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}
