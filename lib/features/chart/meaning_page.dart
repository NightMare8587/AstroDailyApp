import 'package:flutter/material.dart';

import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';
import 'meanings.dart';

/// What a core point (Sun, Moon or Lagna) stands for, and what its sign adds. The text is a draft for review.
class MeaningPage extends StatelessWidget {
  const MeaningPage({super.key, required this.body, required this.bodyName, required this.sign, required this.signName, required this.house, required this.lang, required this.s});
  final String body; // 'Sun' | 'Moon' | 'Lagna'
  final String bodyName, signName, lang;
  final int sign, house;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    final title = s.inSign.replaceAll('{p}', bodyName).replaceAll('{s}', signName);
    Widget section(Key key, String heading, String text) => Container(
          key: key,
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: Night.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(heading, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(text, style: const TextStyle(fontSize: 14, height: 1.55, color: Night.muted)),
          ]),
        );
    return Scaffold(
      backgroundColor: Night.night950,
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, title: Text(title, key: const ValueKey('meaning-title'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
          section(const ValueKey('meaning-body'), bodyName, bodyMeaning[body]!.of(lang)),
          section(const ValueKey('meaning-sign'), title, signMeaning[body]![sign - 1].of(lang)),
        ]),
      ),
    );
  }
}
