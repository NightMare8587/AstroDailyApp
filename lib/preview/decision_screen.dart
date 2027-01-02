import 'package:flutter/material.dart';

import '../core/theme/starry_background.dart';
import '../core/theme/tokens.dart';
import '../features/ask/dhruv_avatar.dart';
import 'answer_screen.dart';
import 'preview_button.dart';

/// Preview of screen 1: ask what the person is deciding.
class DecisionScreen extends StatefulWidget {
  const DecisionScreen({super.key});

  @override
  State<DecisionScreen> createState() => _DecisionScreenState();
}

class _DecisionScreenState extends State<DecisionScreen> {
  static const _choices = [
    ('Marriage', 'Is this person right for me?'),
    ('Job or business', 'Should I take this step?'),
    ('Money', 'Should I buy or invest now?'),
    ('A date', 'Which day is good?'),
  ];
  int _selected = 1;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Night.night950,
    body: StarryBackground(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: DhruvAvatar(size: 88)),
                      const SizedBox(height: 20),
                      const Text(
                        'What are you deciding?',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Night.text),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Get a clear answer before you decide.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 15, color: Night.muted),
                      ),
                      const SizedBox(height: 28),
                      for (var i = 0; i < _choices.length; i++)
                        _Choice(
                          title: _choices[i].$1,
                          line: _choices[i].$2,
                          selected: i == _selected,
                          onTap: () => setState(() => _selected = i),
                        ),
                    ],
                  ),
                ),
              ),
              PreviewButton(
                label: 'Get my answer',
                onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const AnswerScreen())),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Choice extends StatelessWidget {
  const _Choice({required this.title, required this.line, required this.selected, required this.onTap});

  final String title;
  final String line;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: selected ? Night.surfaceRaised : Night.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: selected ? Night.violet : Night.line, width: selected ? 2 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Night.text)),
              const SizedBox(height: 4),
              Text(line, style: const TextStyle(fontSize: 14, color: Night.muted)),
            ],
          ),
        ),
      ),
    ),
  );
}
