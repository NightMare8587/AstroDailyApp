import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../feature_open.dart';
import '../../core/api/kundli.dart';
import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/planet_icon.dart';
import '../premium/lock_card.dart';
import 'chart_diagram.dart';
import '../premium/paywall_page.dart';
import 'chart_lock.dart';
import 'meaning_page.dart';

/// The birth chart as a diagram, in the North Indian or South Indian style.
class ChartSchemePage extends ConsumerWidget {
  const ChartSchemePage({super.key, required this.kundli, required this.profileId});
  final Kundli kundli;
  final String profileId; // whose chart (the other charts are asked for from the server)

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chart = ref.watch(chartKindProvider);
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final style = ref.watch(chartStyleProvider);
    final free = isFreeAccount(ref);

    String kindLabel(String c) => switch (c) {
          'moon' => s.chartMoon,
          'navamsa' => s.chartNavamsa,
          'saptamsa' => s.chartSaptamsa,
          'dashamsa' => s.chartDashamsa,
          _ => s.chartRashi,
        };

    Widget chip(String key, String label, String value) {
      final on = chart == value;
      final locked = free && value != 'rashi' && value != 'moon';
      return Semantics(
        button: true,
        selected: on,
        label: label,
        child: GestureDetector(
          key: ValueKey(key),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (locked) {
              final source = switch (value) {
                'navamsa' => 'chart_navamsa',
                'saptamsa' => 'chart_saptamsa',
                'dashamsa' => 'chart_dashamsa',
                _ => 'chart_scheme',
              };
              PaywallPage.openLocked(context, 'chart_scheme', source: source);
            } else {
              ref.read(chartKindProvider.notifier).set(value);
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(color: on ? Colors.white : Night.surfaceRaised, borderRadius: BorderRadius.circular(99)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: on ? Night.night950 : Night.muted)),
              if (locked) const Padding(padding: EdgeInsets.only(left: 5), child: Icon(Icons.lock_outline_rounded, size: 13, color: Night.gold)),
            ]),
          ),
        ),
      );
    }

    Widget pill(String key, String label, String value) {
      final on = style == value;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          label: label,
          child: GestureDetector(
            key: ValueKey(key),
            behavior: HitTestBehavior.opaque,
            onTap: () => ref.read(chartStyleProvider.notifier).set(value),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(color: on ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(99)),
              alignment: Alignment.center,
              child: Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: on ? Night.night950 : Night.muted)),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Night.night950,
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, title: Text(s.chartScheme)),
      body: StarryBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final c in chartKinds) Padding(padding: const EdgeInsets.only(right: 8), child: chip('chart-$c', kindLabel(c), c)),
                ]),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(color: Night.surfaceRaised, borderRadius: BorderRadius.circular(99)),
                child: Row(children: [pill('scheme-north', s.northStyle, 'north'), pill('scheme-south', s.southStyle, 'south')]),
              ),
              const SizedBox(height: 12),
              Text(style == 'south' ? (chart == 'moon' ? s.schemeSouthMoon : chart == 'rashi' ? s.schemeSouthNote : s.schemeSouthOwn) : (chart == 'moon' ? s.schemeNorthMoon : chart == 'rashi' ? s.schemeNorthNote : s.schemeNorthOwn), key: const ValueKey('scheme-note'), style: const TextStyle(fontSize: 13, height: 1.45, color: Night.muted)),
              if (chart != 'rashi') ...[
                const SizedBox(height: 8),
                Text(switch (chart) { 'moon' => s.moonNote, 'saptamsa' => s.saptamsaNote, 'dashamsa' => s.dashamsaNote, _ => s.navamsaNote }, key: ValueKey('$chart-note'), style: const TextStyle(fontSize: 13, height: 1.45, color: Night.muted)),
              ],
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: Night.line)),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: ChartDiagram(kundli: kundli, lang: settings.lang, style: style, ascLabel: chart == 'moon' ? '' : s.ascShort, chart: chart),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(s.chTapPlanet, key: const ValueKey('scheme-tap-hint'), style: const TextStyle(fontSize: 13, color: Night.muted)),
              const SizedBox(height: 22),
              _Readings(kundli: kundli, profileId: profileId, chart: chart),
              const SizedBox(height: 22),
              Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  key: const ValueKey('scheme-guide'),
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: EdgeInsets.zero,
                  iconColor: Night.muted,
                  collapsedIconColor: Night.muted,
                  title: Text(s.guideTitle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Night.text)),
                  children: [
                    _Step(s.guideH1, style == 'south' ? (chart == 'moon' ? s.guideSouthMoon1 : s.guideSouth1) : (chart == 'moon' ? s.guideNorthMoon1 : s.guideNorth1)),
                    _Step(s.guideH2, style == 'south' ? s.guideSouth2 : s.guideNorth2),
                    _Step(s.guideH3, s.guide3),
                    _Step(s.guideH4, s.guide4),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.title, this.body);
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: Night.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFFCDBFFF))),
          const SizedBox(height: 4),
          Text(body, style: const TextStyle(fontSize: 13.5, height: 1.45, color: Night.text)),
        ]),
      );
}

/// A reading for every planet in the chart that is showing: its sign, its house in that chart, and what they mean.
class _Readings extends ConsumerWidget {
  const _Readings({required this.kundli, required this.profileId, required this.chart});
  final Kundli kundli;
  final String profileId;
  final String chart; // rashi | moon | navamsa | saptamsa | dashamsa

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final lang = settings.lang;
    final free = isFreeAccount(ref);
    // (key, planet name, sign name, house, meaning) per planet
    List<(String, String, String, int, Meaning?, int)>? rows;
    Meaning? lagnaMeaning;
    String? lagnaSign;
    Widget? waiting;
    if (chart == 'rashi') {
      rows = [for (final p in kundli.planets) (p.key, p.name.of(lang), p.sign.name.of(lang), p.house, p.meaning, p.sign.number)];
    } else {
      final data = ref.watch(chartKindDataProvider((profileId, chart)));
      data.when(
        data: (d) {
          rows = [for (final p in d.planets) (p.key, p.name.of(lang), p.sign.name.of(lang), p.house, p.meaning, p.sign.number)];
          lagnaMeaning = d.lagnaMeaning;
          lagnaSign = d.lagna.name.of(lang);
        },
        loading: () => waiting = const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Center(child: CircularProgressIndicator(key: ValueKey('readings-loading')))),
        error: (_, _) => waiting = Center(child: TextButton(key: const ValueKey('readings-retry'), onPressed: () => ref.invalidate(chartKindDataProvider((profileId, chart))), child: Text(s.tryAgain))),
      );
    }
    void open(String key, String name, String signName, int signNumber, int house, Meaning m) => openFeature(context, 'chart_meaning', (_) => MeaningPage(
            meaning: m,
            bodyName: name,
            signName: signName,
            signNumber: signNumber,
            house: house,
            lang: lang,
            s: s,
            planet: chart == 'rashi' ? kundli.planets.where((x) => x.key == key).firstOrNull : null,
            kundli: kundli));
    Widget row(String key, String title, String sub, Meaning? m, {bool lagna = false, VoidCallback? onTap}) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
          key: ValueKey('reading-$key'),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: Night.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              PlanetIcon(lagna ? 'Lagna' : key, size: 34),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  Text(sub, style: const TextStyle(fontSize: 12, color: Color(0xFFB9ADFF))),
                ]),
              ),
              if (!lagna) Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: Night.surfaceRaised, borderRadius: BorderRadius.circular(99)), child: Text(planetAbbr(key, lang), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Night.muted))),
              if (onTap != null) const Icon(Icons.chevron_right_rounded, color: Night.muted),
            ]),
            if (m != null) ...[
              const SizedBox(height: 8),
              if (m.inHouse != null) Text(m.inHouse!.of(lang), style: const TextStyle(fontSize: 13, height: 1.5, color: Night.muted)),
              if (m.inHouse != null) const SizedBox(height: 4),
              Text(m.inSign.of(lang), style: const TextStyle(fontSize: 13, height: 1.5, color: Night.muted)),
            ],
          ]),
        ));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(s.readingsTitle, key: const ValueKey('readings-title'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      if (waiting != null) waiting!,
      if (lagnaMeaning != null && lagnaSign != null) row('lagna', s.chartLagnaRow, lagnaSign!, lagnaMeaning, lagna: true),
      for (final r in (rows ?? const <(String, String, String, int, Meaning?, int)>[]).take(free ? 3 : 99)) row(r.$1, r.$2, '${r.$3} · ${s.houseN.replaceAll('{n}', '${r.$4}')}', r.$5, onTap: r.$5 == null ? null : () => open(r.$1, r.$2, r.$3, r.$6, r.$4, r.$5!)),
      if (free && (rows?.length ?? 0) > 3) LockCard(key: const ValueKey('readings-locked'), feature: 'chart_readings', title: s.chMorePlanets.replaceAll('{n}', '${rows!.length - 3}'), line: s.chMoreLine),
    ]);
  }
}
