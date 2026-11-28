import 'package:flutter/material.dart';

import '../../core/api/kundli.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';

/// What a planet (or the Lagna) stands for, and what its sign and house add. The text comes from the server.
class MeaningPage extends StatelessWidget {
  const MeaningPage({super.key, required this.meaning, required this.bodyName, required this.signName, required this.house, required this.lang, required this.s});
  final Meaning meaning;
  final String bodyName, signName, lang;
  final int? house; // null for the Lagna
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
          section(const ValueKey('meaning-body'), bodyName, meaning.about.of(lang)),
          section(const ValueKey('meaning-sign'), title, meaning.inSign.of(lang)),
          if (meaning.inHouse != null && house != null) section(const ValueKey('meaning-house'), s.houseN.replaceAll('{n}', '$house'), meaning.inHouse!.of(lang)),
        ]),
      ),
    );
  }
}
