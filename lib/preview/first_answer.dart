import 'package:flutter/material.dart';

import '../core/api/decision.dart';
import '../core/theme/starry_background.dart';
import '../core/theme/tokens.dart';
import '../features/decision/answer_screen.dart';
import 'words.dart';

/// PREVIEW ONLY. The first answer (the app's own answer view) with one free date and two follow-ups for Dhruv.
class PreviewFirstAnswer extends StatelessWidget {
  const PreviewFirstAnswer({
    super.key,
    required this.lang,
    required this.answer,
    this.onFollowUp,
    this.arriving = false,
  });
  final String lang;
  final DecisionAnswer answer;
  final bool arriving;
  final ValueChanged<String>? onFollowUp;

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
