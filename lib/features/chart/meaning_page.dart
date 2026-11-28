import 'package:flutter/material.dart';

import '../../core/api/kundli.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';

/// Three small dots: how strongly a planet sits (one tender, two steady, three strong).
class StrengthDots extends StatelessWidget {
  const StrengthDots({super.key, required this.level});
  final String level; // strong | steady | tender

  @override
  Widget build(BuildContext context) {
    final n = level == 'strong' ? 3 : level == 'steady' ? 2 : 1;
    final color = level == 'strong' ? Night.teal : level == 'steady' ? Night.gold : Night.rose;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < 3; i++) Container(width: 6, height: 6, margin: const EdgeInsets.only(left: 3), decoration: BoxDecoration(shape: BoxShape.circle, color: i < n ? color : Colors.white.withValues(alpha: .14))),
    ]);
  }
}

/// What a planet (or the Lagna) stands for, and what its sign and house add. The text comes from the server.
class MeaningPage extends StatelessWidget {
  const MeaningPage({super.key, required this.meaning, required this.bodyName, required this.signName, required this.house, required this.lang, required this.s, this.planet, this.kundli});
  final Meaning meaning;
  final String bodyName, signName, lang;
  final int? house; // null for the Lagna
  final Strings s;
  final KPlanet? planet; // for a planet: its strength and what it looks at
  final Kundli? kundli;

  /// "Looks at houses 4, 7 and 8, where Sun and Moon stand."
  String _aspectsText() {
    final a = planet!.aspects;
    final names = [for (final key in a.planets) kundli?.planets.where((x) => x.key == key).firstOrNull?.name.of(lang) ?? key];
    final houses = a.houses.join(', ');
    return names.isEmpty
        ? s.aspectsNone.replaceAll('{h}', houses)
        : s.aspectsText.replaceAll('{h}', houses).replaceAll('{p}', names.join(', '));
  }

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
          if (planet != null)
            Container(
              key: const ValueKey('meaning-strength'),
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: Night.line)),
              child: Row(children: [
                Expanded(child: Text(s.strengthTitle, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
                Text(planet!.strength.name.of(lang), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                const SizedBox(width: 10),
                StrengthDots(level: planet!.strength.level),
              ]),
            ),
          if (planet != null)
            section(const ValueKey('meaning-aspects'), s.aspectsTitle, _aspectsText()),
        ]),
      ),
    );
  }
}
