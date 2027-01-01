import 'package:flutter/material.dart';

import '../core/i18n/strings.dart';
import '../core/theme/starry_background.dart';
import '../core/theme/tokens.dart';
import '../features/ask/dhruv_avatar.dart';
import '../features/decision/decision_button.dart';
import '../features/decision/mind_tiles.dart';

/// PREVIEW ONLY. "What's on your mind?", with the app's own tiles.
class PreviewQuestion extends StatefulWidget {
  const PreviewQuestion({super.key, required this.lang, required this.onAnswer});
  final String lang;
  final ValueChanged<String> onAnswer;

  @override
  State<PreviewQuestion> createState() => _PreviewQuestionState();
}

class _PreviewQuestionState extends State<PreviewQuestion> {
  String? _choice;

  @override
  Widget build(BuildContext context) {
    final s = Strings(widget.lang);
    return Scaffold(
      backgroundColor: Night.night950,
      body: StarryBackground(
        child: SafeArea(
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 8), children: [
                const Center(child: DhruvAvatar(size: 76)),
                const SizedBox(height: 12),
                Text(s.decTitle, textAlign: TextAlign.center, style: const TextStyle(fontSize: 25, height: 1.25, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(s.decSub, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14.5, color: Night.muted)),
                const SizedBox(height: 18),
                MindGrid(tiles: mindTiles(s), selected: _choice, onTap: (id) => setState(() => _choice = id)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: DecisionButton(
                key: const ValueKey('get-answer'),
                label: s.decGetAnswer,
                onTap: _choice == null ? null : () => widget.onAnswer(_choice!),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
