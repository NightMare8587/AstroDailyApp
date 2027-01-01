import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/decision.dart';
import '../core/i18n/strings.dart';
import '../core/state/chart.dart';
import '../core/theme/starry_background.dart';
import '../core/theme/tokens.dart';
import '../features/chart/chart_diagram.dart';
import '../features/decision/answer_screen.dart';
import '../features/decision/decision_button.dart';
import 'words.dart';

/// PREVIEW ONLY. The first answer (the app's own answer view) with one free date. Before the first reply it offers two
/// follow-ups for Dhruv; for a trial-ad user who has not paid ([onChart] set) it offers the trial, with the chart in small.
class PreviewFirstAnswer extends StatelessWidget {
  const PreviewFirstAnswer({
    super.key,
    required this.lang,
    required this.answer,
    this.onFollowUp,
    this.onChart,
    this.onTrial,
    this.arriving = false,
  });
  final String lang;
  final DecisionAnswer answer;
  final bool arriving;
  final ValueChanged<String>? onFollowUp;
  final VoidCallback? onChart, onTrial;

  @override
  Widget build(BuildContext context) {
    final w = W(lang);
    return Scaffold(
      backgroundColor: Night.night950,
      body: StarryBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Column(children: [
              const DhruvHeader(),
              const SizedBox(height: 16),
              Expanded(
                child: AnswerView(
                  answer: answer,
                  locked: false,
                  arriving: arriving,
                  footer: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (onFollowUp case final ask?) ...[
                      const SizedBox(height: 8),
                      Text(w.askNext, style: const TextStyle(color: Night.muted, fontSize: 13, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      for (final (i, q) in w.followUps.indexed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Material(
                            color: Night.surface,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18), side: BorderSide(color: Night.violet.withValues(alpha: .6))),
                            child: InkWell(
                              key: ValueKey('follow-up-$i'),
                              borderRadius: BorderRadius.circular(18),
                              onTap: () => ask(q),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                                child: Row(children: [
                                  Expanded(child: Text(q, style: const TextStyle(fontSize: 14.5, height: 1.35))),
                                  const SizedBox(width: 8),
                                  const Icon(Icons.arrow_upward_rounded, size: 18, color: Night.cyan),
                                ]),
                              ),
                            ),
                          ),
                        ),
                    ],
                    // One choice only: the trial. The chart is a small picture, not a second button.
                    if (onChart != null) ...[
                      GestureDetector(
                        key: const ValueKey('locked-chart'),
                        behavior: HitTestBehavior.opaque,
                        onTap: onChart,
                        child: Row(children: [
                          SizedBox(width: 96, height: 96, child: _ChartStill(lang: lang)),
                          const SizedBox(width: 12),
                          Expanded(child: Text(w.chartTitle, style: const TextStyle(fontSize: 14, color: Night.muted))),
                        ]),
                      ),
                      const SizedBox(height: 12),
                      DecisionButton(key: const ValueKey('locked-trial'), label: w.startTrial, onTap: onTrial),
                    ],
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The birth chart, small: the full drawing scaled down.
class _ChartStill extends ConsumerWidget {
  const _ChartStill({required this.lang});
  final String lang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chart = ref.watch(kundliProvider('p1')).value;
    if (chart == null) return const SizedBox.shrink();
    return IgnorePointer(
      child: FittedBox(
        child: SizedBox(width: 340, height: 340, child: ChartDiagram(kundli: chart, lang: lang, style: 'north', ascLabel: Strings(lang).wheelLagna)),
      ),
    );
  }
}
