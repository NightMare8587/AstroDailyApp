import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n/strings.dart';
import '../core/state/chart.dart';
import '../core/theme/starry_background.dart';
import '../core/theme/tokens.dart';
import '../features/chart/chart_diagram.dart';
import '../features/decision/decision_button.dart';
import 'words.dart';

/// PREVIEW ONLY. All a trial-ad user who has not paid can see of the chart: the main chart, and the trial offer.
class PreviewMainChart extends ConsumerWidget {
  const PreviewMainChart({super.key, required this.lang, required this.onTrial});
  final String lang;
  final VoidCallback onTrial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = W(lang);
    final s = Strings(lang);
    final chart = ref.watch(kundliProvider('p1')).value;
    return StarryScaffold(
      title: Text(w.chartTitle),
      body: SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Meera Sharma', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const Text('12 Mar 1997 · 07:45 · Pune', style: TextStyle(fontSize: 13, color: Night.muted)),
          const SizedBox(height: 20),
          if (chart != null) AspectRatio(aspectRatio: 1, child: ChartDiagram(kundli: chart, lang: lang, style: 'north', ascLabel: s.wheelLagna)),
          const Spacer(),
          DecisionButton(key: const ValueKey('chart-trial'), label: w.startTrial, onTap: onTrial),
        ]),
      )),
    );
  }
}
