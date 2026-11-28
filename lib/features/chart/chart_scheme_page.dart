import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/kundli.dart';
import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import 'chart_diagram.dart';

/// The birth chart as a diagram, in the North Indian or South Indian style.
class ChartSchemePage extends ConsumerStatefulWidget {
  const ChartSchemePage({super.key, required this.kundli});
  final Kundli kundli;

  @override
  ConsumerState<ChartSchemePage> createState() => _ChartSchemePageState();
}

class _ChartSchemePageState extends ConsumerState<ChartSchemePage> {
  String chart = 'rashi'; // rashi | navamsa

  @override
  Widget build(BuildContext context) {
    final kundli = widget.kundli;
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final style = ref.watch(chartStyleProvider);

    Widget pill(String key, String label, String value, {bool isChart = false}) {
      final on = (isChart ? chart : style) == value;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          label: label,
          child: GestureDetector(
            key: ValueKey(key),
            behavior: HitTestBehavior.opaque,
            onTap: () => isChart ? setState(() => chart = value) : ref.read(chartStyleProvider.notifier).set(value),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(color: on ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(99)),
              alignment: Alignment.center,
              child: Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: on ? Night.night950 : Night.muted)),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Night.night950,
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, title: Text(s.chartScheme)),
      body: StarryBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(color: Night.surfaceRaised, borderRadius: BorderRadius.circular(99)),
                child: Row(children: [pill('chart-rashi', s.chartRashi, 'rashi', isChart: true), pill('chart-navamsa', s.chartNavamsa, 'navamsa', isChart: true)]),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(color: Night.surfaceRaised, borderRadius: BorderRadius.circular(99)),
                child: Row(children: [pill('scheme-north', s.northStyle, 'north'), pill('scheme-south', s.southStyle, 'south')]),
              ),
              const SizedBox(height: 12),
              Text(style == 'south' ? s.schemeSouthNote : s.schemeNorthNote, key: const ValueKey('scheme-note'), style: const TextStyle(fontSize: 13, height: 1.45, color: Night.muted)),
              if (chart == 'navamsa') ...[
                const SizedBox(height: 8),
                Text(s.navamsaNote, key: const ValueKey('navamsa-note'), style: const TextStyle(fontSize: 13, height: 1.45, color: Night.muted)),
              ],
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: Night.line)),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: ChartDiagram(kundli: kundli, lang: settings.lang, style: style, ascLabel: s.ascShort, chart: chart),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(s.planetLetters, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.4, color: Night.muted)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final p in kundli.planets)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(99), border: Border.all(color: Night.line)),
                    child: Text('${planetAbbr(p.key, settings.lang)} · ${p.name.of(settings.lang)}', style: const TextStyle(fontSize: 12.5, color: Night.text)),
                  ),
              ]),
              const SizedBox(height: 22),
              Text(s.guideTitle, key: const ValueKey('scheme-guide'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Night.text)),
              const SizedBox(height: 10),
              _Step(s.guideH1, style == 'south' ? s.guideSouth1 : s.guideNorth1),
              _Step(s.guideH2, style == 'south' ? s.guideSouth2 : s.guideNorth2),
              _Step(s.guideH3, s.guide3),
              _Step(s.guideH4, s.guide4),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.title, this.body);
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: Night.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFFCDBFFF))),
          const SizedBox(height: 4),
          Text(body, style: const TextStyle(fontSize: 13.5, height: 1.45, color: Night.text)),
        ]),
      );
}
