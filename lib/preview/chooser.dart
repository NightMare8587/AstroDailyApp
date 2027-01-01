import 'package:flutter/material.dart';

import '../core/theme/starry_background.dart';
import '../core/theme/tokens.dart';
import '../features/decision/decision_button.dart';

/// PREVIEW ONLY. Which person to try the app as.
class PreviewChooser extends StatelessWidget {
  const PreviewChooser({super.key, required this.onChoose});
  final void Function(bool trialAd, bool yearly, String lang) onChoose;

  @override
  Widget build(BuildContext context) {
    Widget block(String kind, String title, String line) => Container(
          padding: const EdgeInsets.all(16),
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: Night.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(line, style: const TextStyle(fontSize: 14, height: 1.4, color: Night.muted)),
            const SizedBox(height: 14),
            Row(children: [
              for (final (code, label) in const [('en', 'English'), ('hi', 'हिन्दी')]) ...[
                if (code == 'hi') const SizedBox(width: 10),
                Expanded(
                  child: DecisionButton(key: ValueKey('choose-$kind-$code'), label: label, onTap: () => onChoose(kind == 'ad', kind == 'yearly', code)),
                ),
              ],
            ]),
          ]),
        );
    return Scaffold(
      backgroundColor: Night.night950,
      body: StarryBackground(
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 24, 20, 24), children: [
            const Text('AstroDaily · build 26 preview', textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text('A dummy app with an invented person. No login, no server, no payment.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.45, color: Night.muted)),
            const SizedBox(height: 28),
            block('ad', 'From an ad', 'The app is open to all. The paywall offers 3 free days.'),
            block('organic', 'Organic, monthly', 'The same open app. Subscribe at ₹299 a month, with no free trial.'),
            block('yearly', 'Organic, yearly', 'The same open app. Subscribe at ₹1,299 a year, with no free trial.'),
            const Text('To start again, tap the PREVIEW strip at the top.', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: Night.gold)),
          ]),
        ),
      ),
    );
  }
}
