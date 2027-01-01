import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../feature_open.dart';
import '../discovery/open_discovery_feature.dart';
import '../../core/api/kundli.dart';
import '../../core/api/models.dart';
import '../../core/i18n/strings.dart';
import '../../core/i18n/open_start_strings.dart';
import '../../core/state/auth.dart';
import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/theme/planet_icon.dart';
import '../../core/theme/tokens.dart';
import '../auth/birth_city_page.dart';
import '../auth/birth_details_page.dart';
import '../auth/launch_screen.dart' show ZodiacRow;
import '../auth/setup_screen.dart' show BirthTimePage;
import 'chart_lock.dart';
import '../premium/premium_hint.dart';
import 'chart_scheme_page.dart';
import 'dasha_page.dart';
import 'yogas_page.dart';
import 'love_page.dart';
import '../../core/discovery/discovery_rules.dart';
import 'meaning_page.dart';

class ChartScreen extends ConsumerWidget {
  const ChartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final auth = ref.watch(authProvider);
    final profiles = ref.watch(profilesProvider);

    Widget card(Widget child) => Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: Night.line)),
          child: child,
        );

    Widget page(Widget child) => SafeArea(child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [child]));

    if (!auth.signedIn || !auth.user!.consented) {
      return page(card(Text(s.chartSignIn, key: const ValueKey('chart-sign-in'), style: const TextStyle(height: 1.55))));
    }
    if (profiles.isLoading) {
      return const SafeArea(child: Center(child: CircularProgressIndicator()));
    }
    final all = profiles.value ?? const <BirthProfile>[];
    final me = primaryProfile(all);
    final picked = ref.watch(chartProfileProvider);
    final profile = all.where((p) => p.id == picked).firstOrNull ?? me;
    final isMe = profile?.id == me?.id;
    final chips = all.length > 1 ? _ProfileChips(profiles: all, selected: profile!.id, meId: me!.id, myName: auth.user!.displayName) : null;
    // Love match for someone whose chart cannot be drawn yet: it asks for what is missing first.
    Widget compat() => CompatRow(onTap: () => openDiscoveredFeature(context, ref, DiscoveryFeature.match, source: 'chart'));
    if (profile == null) {
      return page(Column(children: [card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.addBirth, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 6),
        Text(s.addBirthBody, style: const TextStyle(color: Night.muted, height: 1.5)),
        const SizedBox(height: 14),
        FilledButton(
          key: const ValueKey('chart-add-birth'),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BirthDetailsPage())),
          child: Text(s.addBirth),
        ),
      ])), const SizedBox(height: 12), compat()]));
    }

    final name = isMe ? auth.user!.displayName : profile.label;
    if (!profile.exact) {
      // No birth time or no birth city: no lagna, houses or periods. Only the Moon sign is known.
      final sign = profile.moonSign;
      final lang = ref.watch(settingsProvider).lang;
      return page(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (chips != null) ...[chips, const SizedBox(height: 12)],
        _ProfileRow(name: name, profile: profile, lang: lang),
        const SizedBox(height: 16),
        if (isMe) ...[compat(), const SizedBox(height: 12)],
        if (sign != null)
          Container(
            key: const ValueKey('chart-moon-only'),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 18),
            decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: Night.line)),
            child: Column(children: [
              Text(s.yourMoonSign.toUpperCase(), style: const TextStyle(color: Night.cyan, fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
              const SizedBox(height: 10),
              Text(moonSigns[sign - 1].of(lang), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
            ]),
          ),
        const SizedBox(height: 12),
        card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            profile.timeKnown ? s.chartNeedsCity : (profile.placeApproximate ? s.chartNeedsBoth : s.chartNeedsTime),
            key: ValueKey(profile.timeKnown ? 'chart-needs-city' : (profile.placeApproximate ? 'chart-needs-both' : 'chart-needs-time')),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          const SizedBox(height: 6),
          Text(
            profile.timeKnown ? s.chartNeedsCityBody : (profile.placeApproximate ? s.chartNeedsBothBody : s.chartNeedsTimeBody),
            style: const TextStyle(color: Night.muted, height: 1.5, fontSize: 13),
          ),
          const SizedBox(height: 14),
          if (!profile.timeKnown)
            FilledButton(
              key: const ValueKey('chart-add-time'),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BirthTimePage(profileId: profile.id))),
              child: Text(s.addBirthTime),
            ),
          if (!profile.timeKnown && profile.placeApproximate) const SizedBox(height: 8),
          if (profile.placeApproximate)
            FilledButton(
              key: const ValueKey('chart-add-city'),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BirthCityPage(profile: profile))),
              child: Text(s.addBirthCity),
            ),
        ])),
      ]));
    }

    final chart = ref.watch(kundliProvider(profile.id));
    return chart.when(
      loading: () => const SafeArea(child: Center(child: CircularProgressIndicator())),
      error: (e, _) => page(card(Column(children: [
        Text(s.loadError, key: const ValueKey('chart-error'), textAlign: TextAlign.center),
        const SizedBox(height: 14),
        FilledButton(key: const ValueKey('chart-retry'), onPressed: () => ref.invalidate(kundliProvider(profile.id)), child: Text(s.retry)),
      ]))),
      data: (k) => _ChartBody(name: name, profile: profile, kundli: k, isMe: isMe, chips: chips),
    );
  }
}

/// Whose chart to show: you, and each person saved for matching.
class _ProfileChips extends ConsumerWidget {
  const _ProfileChips({required this.profiles, required this.selected, required this.meId, required this.myName});
  final List<BirthProfile> profiles;
  final String selected;
  final String meId;
  final String myName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ordered = [for (final p in profiles) if (p.id == meId) p, for (final p in profiles) if (p.id != meId) p];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final p in ordered)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              key: ValueKey('chart-person-${p.id}'),
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (p.id != meId && isFreeAccount(ref)) {
                  final s = ref.read(settingsProvider).s;
                  showModalBottomSheet<void>(
                    context: context,
                    useSafeArea: true,
                    builder: (context) => SafeArea(child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: PremiumHint(label: s.familyChartHint(p.label), source: 'chart_profile', subject: p.label),
                    )),
                  );
                } else {
                  ref.read(chartProfileProvider.notifier).select(p.id == meId ? null : p.id);
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(color: p.id == selected ? Colors.white : Night.surfaceRaised, borderRadius: BorderRadius.circular(99)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(p.id == meId ? myName : p.label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.id == selected ? Night.night950 : Night.muted)),
                  if (p.id != meId && isFreeAccount(ref)) const Padding(padding: EdgeInsets.only(left: 5), child: Icon(Icons.lock_outline_rounded, size: 13, color: Night.muted, key: ValueKey('chart-person-lock'))),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

/// "14 Aug 1996 · 7:45 AM · Pune".
String birthLine(BirthProfile p, String lang) {
  final parts = <String>[];
  final s = Strings(lang);
  final d = DateTime.tryParse(p.birthDate);
  if (d != null) {
    try {
      parts.add(DateFormat('d MMM y', lang).format(d));
    } catch (_) {
      parts.add(p.birthDate);
    }
  }
  final t = p.birthTime;
  if (t != null) {
    final h = int.parse(t.substring(0, 2)), m = t.substring(3, 5);
    parts.add('${h % 12 == 0 ? 12 : h % 12}:$m ${h < 12 ? s.am : s.pm}');
  }
  final place = p.placeName?.split(',').first.trim();
  if (place != null && place.isNotEmpty) parts.add(place);
  return parts.join(' · ');
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({required this.name, required this.profile, required this.lang});
  final String name;
  final BirthProfile profile;
  final String lang;

  @override
  Widget build(BuildContext context) => Row(children: [
        Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: const BoxDecoration(gradient: Night.glow, shape: BoxShape.circle),
          child: Text(name.characters.first.toUpperCase(), style: const TextStyle(color: Night.night950, fontWeight: FontWeight.w800, fontSize: 18)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, key: const ValueKey('chart-name'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(birthLine(profile, lang), key: const ValueKey('chart-birth'), style: const TextStyle(fontSize: 12, color: Night.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
      ]);
}

class _ChartBody extends ConsumerStatefulWidget {
  const _ChartBody({required this.name, required this.profile, required this.kundli, required this.isMe, this.chips});
  final String name;
  final BirthProfile profile;
  final Kundli kundli;
  final bool isMe; // the signed-in person's own chart (the soulmate card is only for them)
  final Widget? chips; // who's chart: shown when there is more than one person

  @override
  ConsumerState<_ChartBody> createState() => _ChartBodyState();
}

class _ChartBodyState extends ConsumerState<_ChartBody> {
  int _tab = 0; // 0 core, 1 planets, 2 dasha

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final lang = settings.lang;
    final k = widget.kundli;

    Widget seg(int i, String key, String label) {
      final on = _tab == i;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          label: label,
          child: GestureDetector(
            key: ValueKey(key),
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _tab = i),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 9),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: on ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(99)),
              child: Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: on ? Night.night950 : Night.muted)),
            ),
          ),
        ),
      );
    }

    return SafeArea(
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 24), children: [
        if (widget.chips != null) ...[widget.chips!, const SizedBox(height: 12)],
        _ProfileRow(name: widget.name, profile: widget.profile, lang: lang),
        const SizedBox(height: 6),
        _Wheel(kundli: k, s: s, lang: lang, onScheme: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChartSchemePage(kundli: k, profileId: widget.profile.id)))),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: Night.surfaceRaised, borderRadius: BorderRadius.circular(99)),
          child: Row(children: [seg(0, 'seg-core', s.segCore), seg(1, 'seg-planets', s.segPlanets), seg(2, 'seg-dasha', s.segDasha)]),
        ),
        const SizedBox(height: 14),
        if (_tab == 0) _Core(kundli: k, s: s, lang: lang, isMe: widget.isMe),
        if (_tab == 1) _Planets(kundli: k, s: s, lang: lang),
        if (_tab == 2) _Dasha(kundli: k, s: s, lang: lang),
      ]),
    );
  }
}

/// The lagna sign as a big glowing glyph, with the Moon sign, birth star, Sun sign and element around it.
class _Wheel extends StatelessWidget {
  const _Wheel({required this.kundli, required this.s, required this.lang, required this.onScheme});
  final Kundli kundli;
  final Strings s;
  final String lang;
  final VoidCallback onScheme;

  @override
  Widget build(BuildContext context) {
    final moon = kundli.planet('Moon'), sun = kundli.planet('Sun');
    final lagnaSign = kundli.lagna.sign;
    final element = [s.elFire, s.elEarth, s.elAir, s.elWater][elementOf(lagnaSign.number)];

    Widget label(String caption, String value, {bool right = false}) => Column(
          crossAxisAlignment: right ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(caption, style: const TextStyle(fontSize: 11.5, color: Color(0xFF6F6C99), height: 1.25)),
            Text(value, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        );

    return SizedBox(
      height: 262,
      child: Stack(alignment: Alignment.center, children: [
        Container(width: 216, height: 216, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0x1FCDBFFF)))),
        Container(
          width: 176,
          height: 176,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0x38CDBFFF)),
            gradient: const RadialGradient(colors: [Color(0x803A2B93), Color(0x1A140F3D)], stops: [0, .66]),
          ),
        ),
        Column(mainAxisSize: MainAxisSize.min, children: [
          ShaderMask(
            shaderCallback: (r) => Night.glow.createShader(r),
            child: Text(ZodiacRow.glyphs[lagnaSign.number - 1], key: const ValueKey('wheel-glyph'), style: const TextStyle(fontFamily: 'ZodiacSymbols', fontSize: 66, height: 1.4, color: Colors.white)), // a tall line box, so the whole glyph gets the colour
          ),
          const SizedBox(height: 0),
          Text('${s.wheelLagna} · ${lagnaSign.name.of(lang)}', key: const ValueKey('wheel-lagna'), style: const TextStyle(fontSize: 12, color: Night.muted)),
        ]),
        Positioned(left: 0, top: 36, width: 100, child: KeyedSubtree(key: const ValueKey('wheel-moon'), child: label(s.wheelMoon, moon.sign.name.of(lang)))),
        Positioned(right: 0, top: 36, width: 100, child: KeyedSubtree(key: const ValueKey('wheel-star'), child: label(s.wheelStar, moon.nakshatra.name.of(lang), right: true))),
        Positioned(left: 0, bottom: 52, width: 100, child: KeyedSubtree(key: const ValueKey('wheel-sun'), child: label(s.wheelSun, sun.sign.name.of(lang)))),
        Positioned(right: 0, bottom: 52, width: 100, child: KeyedSubtree(key: const ValueKey('wheel-element'), child: label(s.wheelElement, element, right: true))),
        Positioned(
          bottom: 0,
          child: GestureDetector(
            key: const ValueKey('chart-scheme'),
            behavior: HitTestBehavior.opaque,
            onTap: onScheme,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: BoxDecoration(color: const Color(0x388B5CF6), borderRadius: BorderRadius.circular(99), border: Border.all(color: const Color(0x8C8B5CF6))),
              child: Text(s.chartScheme, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFFE4DCFF))),
            ),
          ),
        ),
      ]),
    );
  }
}

/// A round placeholder for the planet picture: the planet's letters. Pictures come later.
String _inSign(Strings s, String planet, String sign) => s.inSign.replaceAll('{p}', planet).replaceAll('{s}', sign);

class _Core extends ConsumerWidget {
  const _Core({required this.kundli, required this.s, required this.lang, required this.isMe});
  final Kundli kundli;
  final Strings s;
  final String lang;
  final bool isMe; // the soulmate card is the signed-in person's own

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final free = isFreeAccount(ref);
    Widget card(String key, String planet, String tag, String title, String sub, Meaning? meaning, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Material(
            color: Night.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Night.line)),
            child: InkWell(
              key: ValueKey(key),
              borderRadius: BorderRadius.circular(20),
              onTap: meaning == null ? null : onTap, // no text for it (yet): nothing to open
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  PlanetIcon(planet, size: 52),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(color: Night.surfaceRaised, borderRadius: BorderRadius.circular(99)),
                        child: Text(tag, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFFCDBFFF))),
                      ),
                      const SizedBox(height: 5),
                      Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                      Text(sub, style: const TextStyle(fontSize: 12, color: Color(0xFFB9ADFF))),
                    ]),
                  ),
                  if (meaning != null) const Icon(Icons.chevron_right_rounded, color: Night.muted),
                ]),
              ),
            ),
          ),
        );

    void open(Meaning meaning, String bodyName, String signName, int signNumber, int? house, {KPlanet? planet}) => openFeature(context, 'chart_meaning', (_) => MeaningPage(meaning: meaning, bodyName: bodyName, signName: signName, signNumber: signNumber, house: house, lang: lang, s: s, planet: planet, kundli: kundli));

    final sun = kundli.planet('Sun'), moon = kundli.planet('Moon');
    return Column(children: [
      if (isMe)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Night.rose.withValues(alpha: .28),
                blurRadius: 18,
                spreadRadius: 1,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.lerp(Night.rose, Night.night950, .38)!,
                    Color.lerp(Night.violet, Night.night950, .22)!,
                  ],
                ),
                border: Border.all(
                  color: Night.rose.withValues(alpha: .55),
                ),
              ),
              child: InkWell(
                key: const ValueKey('core-love'),
                borderRadius: BorderRadius.circular(20),
                onTap: () =>
                    openFeature(context, 'love', (_) => const LovePage()),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      PlanetIcon('Venus', size: 52),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: .18),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                s.loveTag,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                const Icon(
                                  Icons.favorite_rounded,
                                  color: Colors.white,
                                  size: 17,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    s.loveCardTitle,
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.white.withValues(alpha: .8),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      card('core-sun', 'Sun', s.tagSun, _inSign(s, sun.name.of(lang), sun.sign.name.of(lang)), s.houseArea(sun.house), sun.meaning,
          () => open(sun.meaning!, sun.name.of(lang), sun.sign.name.of(lang), sun.sign.number, sun.house, planet: sun)),
      card('core-moon', 'Moon', s.tagMoon, _inSign(s, moon.name.of(lang), moon.sign.name.of(lang)), s.houseArea(moon.house), moon.meaning,
          () => open(moon.meaning!, moon.name.of(lang), moon.sign.name.of(lang), moon.sign.number, moon.house, planet: moon)),
      card('core-lagna', 'Lagna', s.tagLagna, _inSign(s, s.wheelLagna, kundli.lagna.sign.name.of(lang)), s.houseArea(1), kundli.lagna.meaning,
          () => open(kundli.lagna.meaning!, s.wheelLagna, kundli.lagna.sign.name.of(lang), kundli.lagna.sign.number, null)),
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: Night.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Night.line)),
          child: InkWell(
            key: const ValueKey('core-yogas'),
            borderRadius: BorderRadius.circular(20),
            onTap: () => openFeature(context, 'yogas', (_) => YogasPage(kundli: kundli, lang: lang, s: s)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                const Icon(Icons.auto_awesome_rounded, color: Night.gold),
                const SizedBox(width: 12),
                Expanded(child: Text(s.yogasTitle, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700))),
                Text(free && kundli.yogas.length > 1 ? s.chYogasFree.replaceAll('{n}', '${kundli.yogas.length}') : '${kundli.yogas.length}', key: const ValueKey('core-yogas-count'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Night.gold)),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right_rounded, color: Night.muted),
              ]),
            ),
          ),
        ),
      ),
      if (free)
        PremiumHint(
          key: const ValueKey('chart-premium-card'), label: s.birthChartHint, source: 'chart_premium',
        ),
    ]);
  }
}

class _Planets extends StatelessWidget {
  const _Planets({required this.kundli, required this.s, required this.lang});
  final Kundli kundli;
  final Strings s;
  final String lang;

  @override
  Widget build(BuildContext context) {
    Widget tag(String text, Color color) => Container(
          margin: const EdgeInsets.only(left: 6),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(color: color.withValues(alpha: .16), borderRadius: BorderRadius.circular(99)),
          child: Text(text, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: color)),
        );
    final rows = <Widget>[];
    for (var i = 0; i < kundli.planets.length; i++) {
      final p = kundli.planets[i];
      final dignity = switch (p.dignity) { 'own' => s.ownSign, 'exalted' => s.exalted, 'debilitated' => s.debilitated, _ => null };
      final meaning = p.meaning;
      rows.add(Container(
        decoration: BoxDecoration(border: i == kundli.planets.length - 1 ? null : const Border(bottom: BorderSide(color: Night.line))),
        child: InkWell(
        key: ValueKey('planet-${p.key}'),
        // The text for a planet comes from the server; with none (yet) the row is just facts and does not open.
        onTap: meaning == null
            ? null
            : () => openFeature(context, 'chart_meaning', (_) => MeaningPage(meaning: meaning, bodyName: p.name.of(lang), signName: p.sign.name.of(lang), signNumber: p.sign.number, house: p.house, lang: lang, s: s, planet: p, kundli: kundli)),
        child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(children: [
          PlanetIcon(p.key, size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // A Wrap, so the tags drop to a second line instead of overflowing on a narrow phone or with big text.
              Wrap(crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 3, children: [
                Text(p.name.of(lang), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                if (p.retrograde) tag(s.retro, Night.rose),
                if (dignity != null) tag(dignity, Night.teal),
              ]),
              Text('${p.sign.name.of(lang)} ${p.degree.round()}° · ${p.nakshatra.name.of(lang)} ${p.pada}', style: const TextStyle(fontSize: 12, color: Night.muted)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            ConstrainedBox(constraints: const BoxConstraints(maxWidth: 104), child: Text(s.houseArea(p.house), textAlign: TextAlign.end, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: Night.muted))),
            const SizedBox(height: 4),
            StrengthDots(level: p.strength.level),
          ]),
          if (meaning != null) const Icon(Icons.chevron_right_rounded, size: 20, color: Night.muted),
        ]),
        ),
        ),
      ));
    }
    return Container(
      decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: Night.line)),
      child: Column(children: rows),
    );
  }
}

class _Dasha extends StatelessWidget {
  const _Dasha({required this.kundli, required this.s, required this.lang});
  final Kundli kundli;
  final Strings s;
  final String lang;

  String _date(DateTime d) {
    try {
      return DateFormat('d MMM y', lang).format(d);
    } catch (_) {
      return d.toIso8601String().substring(0, 10);
    }
  }

  void _open(BuildContext context, KPeriod p) => openFeature(context, 'dasha', (_) => DashaPeriodPage(period: p, lang: lang, s: s));

  /// How far through the period today is, 0..1 (the dates are the birth place's own calendar days).
  double _progress(KPeriod p) {
    final now = DateTime.now();
    final today = DateTime.utc(now.year, now.month, now.day);
    final total = p.end.difference(p.start).inHours;
    if (total <= 0) return 1;
    return (today.difference(p.start).inHours / total).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final d = kundli.dasha;

    Widget bar(double value, {double height = 6}) => ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: Stack(children: [
            Container(height: height, color: Colors.white.withValues(alpha: .08)),
            FractionallySizedBox(widthFactor: value, child: Container(height: height, decoration: const BoxDecoration(gradient: Night.glow))),
          ]),
        );

    Widget running(String caption, KPeriod? p, {required double icon, required double nameSize}) => p == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(children: [
              Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                SizedBox(width: 58, child: Center(child: PlanetIcon(p.lord.en, size: icon))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.lord.of(lang), style: TextStyle(fontSize: nameSize, fontWeight: FontWeight.w800)),
                    Text(caption, style: const TextStyle(fontSize: 12.5, color: Night.muted)),
                  ]),
                ),
                const SizedBox(width: 8),
                Flexible(child: Text(s.untilDate.replaceAll('{d}', _date(p.end)), textAlign: TextAlign.end, maxLines: 2, style: const TextStyle(fontSize: 12.5, color: Night.muted))),
              ]),
              const SizedBox(height: 10),
              bar(_progress(p)),
            ]),
          );

    return Column(children: [
      if (d.mahadasha != null)
        Container(
          key: const ValueKey('dasha-running'),
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Night.line),
            gradient: const RadialGradient(center: Alignment(-0.9, -0.9), radius: 1.4, colors: [Color(0x553A2B93), Night.surface]),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.runningPeriod.toUpperCase(), style: const TextStyle(color: Night.cyan, fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
            const SizedBox(height: 14),
            InkWell(
              key: const ValueKey('dasha-open-running'),
              borderRadius: BorderRadius.circular(14),
              onTap: () => _open(context, d.mahadashas.firstWhere((m) => m.start == d.mahadasha!.start, orElse: () => d.mahadasha!)),
              child: running(s.mahadasha, d.mahadasha, icon: 58, nameSize: 20),
            ),
            running(s.antardasha, d.antardasha, icon: 40, nameSize: 16),
            running(s.pratyantar, d.pratyantardasha, icon: 32, nameSize: 14.5),
          ]),
        ),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: Night.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.allPeriods.toUpperCase(), style: const TextStyle(color: Night.cyan, fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
          const SizedBox(height: 10),
          for (final (i, m) in d.mahadashas.indexed)
            Builder(builder: (context) {
              final now = d.mahadasha != null && d.mahadasha!.start == m.start;
              final past = d.mahadasha != null && !m.end.isAfter(d.mahadasha!.start); // already over
              final last = i == d.mahadashas.length - 1;
              return InkWell(
                key: ValueKey(now ? 'dasha-now' : 'dasha-${m.start.year}'),
                onTap: () => _open(context, m),
                child: IntrinsicHeight(
                child: Opacity(
                  opacity: past ? 0.5 : 1,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    SizedBox(
                      width: 44,
                      child: Column(children: [
                        Container(
                          decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: now ? [BoxShadow(color: Night.cyan.withValues(alpha: .55), blurRadius: 14, spreadRadius: 1)] : null),
                          child: PlanetIcon(m.lord.en, size: now ? 44 : 34),
                        ),
                        if (!last) Expanded(child: Container(width: 2, margin: const EdgeInsets.symmetric(vertical: 4), color: Colors.white.withValues(alpha: .12))),
                      ]),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 14, top: 6),
                        child: Row(children: [
                          Expanded(child: Text(m.lord.of(lang), style: TextStyle(fontSize: now ? 16 : 14.5, fontWeight: now ? FontWeight.w800 : FontWeight.w600))),
                          Text('${m.start.year} – ${m.end.year}', style: TextStyle(fontSize: 12.5, color: now ? Night.text : Night.muted)),
                        ]),
                      ),
                    ),
                  ]),
                ),
                ),
              );
            }),
        ]),
      ),
    ]);
  }
}
