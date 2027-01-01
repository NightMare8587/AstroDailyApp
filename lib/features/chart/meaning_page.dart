import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/kundli.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/planet_icon.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import 'chart_lock.dart';
import 'fact_widgets.dart';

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
class MeaningPage extends ConsumerWidget {
  const MeaningPage({super.key, required this.meaning, required this.bodyName, required this.signName, required this.signNumber, required this.house, required this.lang, required this.s, this.planet, this.kundli});
  final Meaning meaning;
  final String bodyName, signName, lang;
  final int signNumber; // 1..12, for the sign's picture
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
  Widget build(BuildContext context, WidgetRef ref) {
    final free = isFreeAccount(ref);
    final title = s.inSign.replaceAll('{p}', bodyName).replaceAll('{s}', signName);
    Widget section(Key key, String heading, String text, {Widget? extra, String? lockCta}) => Container(
          key: key,
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: Night.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(heading, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            if (extra != null) ...[const SizedBox(height: 10), extra],
            const SizedBox(height: 8),
            if (lockCta != null) PeekLock(feature: 'chart_meaning', subject: title, text: text, cta: lockCta) else Text(text, style: const TextStyle(fontSize: 14, height: 1.55, color: Night.muted)),
          ]),
        );
    // The planets it looks at, as the same small icon chips the love page uses.
    Widget? lookedAt() {
      final keys = planet?.aspects.planets ?? const <String>[];
      if (keys.isEmpty) return null;
      return Wrap(spacing: 10, runSpacing: 10, children: [
        for (final key in keys)
          Container(
            key: ValueKey('meaning-aspect-$key'),
            padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
            decoration: BoxDecoration(color: Night.surfaceRaised, borderRadius: BorderRadius.circular(99), border: Border.all(color: Night.line)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              PlanetIcon(key, size: 30),
              const SizedBox(width: 8),
              Text(kundli?.planets.where((x) => x.key == key).firstOrNull?.name.of(lang) ?? key, style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
      ]);
    }
    return Scaffold(
      backgroundColor: Night.night950,
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, title: Text(title, key: const ValueKey('meaning-title'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
      body: StarryBackground(child: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
          FactHeader(
            key: const ValueKey('meaning-header'),
            picture: planet != null ? Padding(padding: const EdgeInsets.only(bottom: 6), child: PlanetIcon(planet!.key, size: 84)) : SignGlyph(signNumber, 72),
            title: title,
          ),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              FactTile(key: const ValueKey('meaning-tile-sign'), icon: SignGlyph(signNumber, 38), label: s.tileSign, value: signName),
              const SizedBox(width: 10),
              FactTile(key: const ValueKey('meaning-tile-house'), icon: const Icon(Icons.home_rounded, size: 34, color: Night.violet), label: s.tileHouse, value: '${house ?? 1}'),
              if (planet != null) ...[
                const SizedBox(width: 10),
                FactTile(key: const ValueKey('meaning-strength'), icon: StrengthDots(level: planet!.strength.level), label: s.strengthTitle, value: planet!.strength.name.of(lang)),
              ],
            ]),
          ),
          const SizedBox(height: 18),
          section(const ValueKey('meaning-body'), bodyName, meaning.about.of(lang)),
          section(const ValueKey('meaning-sign'), title, meaning.inSign.of(lang)),
          if (meaning.inHouse != null && house != null) section(const ValueKey('meaning-house'), s.houseAreaN(house!), meaning.inHouse!.of(lang), lockCta: free ? s.chLockHouse : null),
          if (planet != null) section(const ValueKey('meaning-aspects'), s.aspectsTitle, _aspectsText(), extra: free ? null : lookedAt(), lockCta: free ? s.chLockAspects : null),
        ]),
      )),
    );
  }
}
