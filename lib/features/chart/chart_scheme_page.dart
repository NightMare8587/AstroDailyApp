import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/kundli.dart';
import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import 'chart_diagram.dart';

/// The birth chart as a diagram, in the North Indian or South Indian style.
class ChartSchemePage extends ConsumerWidget {
  const ChartSchemePage({super.key, required this.kundli});
  final Kundli kundli;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final style = ref.watch(chartStyleProvider);

    Widget pill(String key, String label, String value) {
      final on = style == value;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          label: label,
          child: GestureDetector(
            key: ValueKey(key),
            behavior: HitTestBehavior.opaque,
            onTap: () => ref.read(chartStyleProvider.notifier).set(value),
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
                child: Row(children: [pill('scheme-north', s.northStyle, 'north'), pill('scheme-south', s.southStyle, 'south')]),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: Night.line)),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: ChartDiagram(kundli: kundli, lang: settings.lang, style: style, ascLabel: s.ascShort),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
