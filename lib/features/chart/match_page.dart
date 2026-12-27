import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/models.dart';
import '../../core/state/auth.dart';
import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../auth/birth_details_page.dart';
import 'match_pair_circles.dart';
import 'match_result_page.dart';

export 'match_result_page.dart' show MatchResultPage;

/// Choose who to match with: a saved person, or a new one.
class MatchPage extends ConsumerWidget {
  const MatchPage({super.key});

  void _open(BuildContext context, BirthProfile p) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => MatchResultPage(profile: p)));

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final saved = await Navigator.of(context).push<BirthProfile>(
      MaterialPageRoute(builder: (_) => const BirthDetailsPage(other: true)),
    );
    if (saved == null) return;
    ref.invalidate(profilesProvider);
    if (context.mounted) _open(context, saved);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final profiles = ref.watch(profilesProvider).value ?? const <BirthProfile>[];
    final me = primaryProfile(profiles);
    final others = [for (final p in profiles) if (p.id != me?.id) p];
    final int? rawSign = me?.moonSign ??
        (me != null && me.timeKnown
            ? ref.watch(kundliProvider(me.id)).value?.planet('Moon').sign.number
            : null) ??
        settings.rashi;
    final mySign = (rawSign != null && rawSign >= 1 && rawSign <= 12) ? rawSign : null;

    final kootas = [
      (key: 'gana', title: s.kootaGana, desc: s.kootaGanaDesc, points: 6, color: Night.violet),
      (key: 'bhakoot', title: s.kootaBhakoot, desc: s.kootaBhakootDesc, points: 7, color: Night.rose),
      (key: 'nadi', title: s.kootaNadi, desc: s.kootaNadiDesc, points: 8, color: Night.teal),
      (key: 'graha_maitri', title: s.kootaMaitri, desc: s.kootaMaitriDesc, points: 5, color: Night.blue),
      (key: 'yoni', title: s.kootaYoni, desc: s.kootaYoniDesc, points: 4, color: Night.gold),
      (key: 'tara', title: s.kootaTara, desc: s.kootaTaraDesc, points: 3, color: const Color(0xFFF2C94C)),
      (key: 'vashya', title: s.kootaVashya, desc: s.kootaVashyaDesc, points: 2, color: Night.cyan),
      (key: 'varna', title: s.kootaVarna, desc: s.kootaVarnaDesc, points: 1, color: const Color(0xFFA78BFA)),
    ];

    Widget kootaTile(({String key, String title, String desc, int points, Color color}) k) => Expanded(
          child: Container(
            key: ValueKey('match-koota-${k.key}'),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: Night.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Night.line),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 3.5,
                  height: 28,
                  decoration: BoxDecoration(
                    color: k.color,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        k.title,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: Night.text,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        k.desc,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Night.muted,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '${k.points}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Night.muted,
                  ),
                ),
              ],
            ),
          ),
        );

    return Scaffold(
      backgroundColor: Night.night950,
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, title: Text(s.matchTitle)),
      body: StarryBackground(
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
                  children: [
                    Container(
                      key: const ValueKey('match-hero'),
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                      decoration: BoxDecoration(
                        color: Night.surface.withValues(alpha: .88),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: Night.line),
                      ),
                      child: Column(
                        children: [
                          MatchPairCircles(
                            mySign: mySign,
                            youLabel: s.matchYou,
                            themLabel: s.matchThem,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            s.matchHeroTitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            s.matchHeroSubtitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Night.muted,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (others.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Text(
                        s.matchPick,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.4, color: Night.muted),
                      ),
                      const SizedBox(height: 10),
                      for (final p in others)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Material(
                            color: Night.surface,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                              side: const BorderSide(color: Night.line),
                            ),
                            child: InkWell(
                              key: ValueKey('match-person-${p.id}'),
                              borderRadius: BorderRadius.circular(18),
                              onTap: p.timeKnown ? () => _open(context, p) : null,
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(children: [
                                  const Icon(Icons.person_outline_rounded, color: Night.cyan),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text(p.label, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                                      Text(p.timeKnown ? p.birthDate : s.matchNeedsTime, style: const TextStyle(fontSize: 12, color: Night.muted)),
                                    ]),
                                  ),
                                  if (p.timeKnown) const Icon(Icons.chevron_right_rounded, color: Night.muted),
                                ]),
                              ),
                            ),
                          ),
                        ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.matchWhatChecked,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Night.text),
                          ),
                        ),
                        Text(
                          s.matchPointsLabel,
                          style: const TextStyle(fontSize: 13.5, color: Night.muted),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (var row = 0; row < 4; row++) ...[
                      if (row > 0) const SizedBox(height: 8),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            kootaTile(kootas[row * 2]),
                            const SizedBox(width: 10),
                            kootaTile(kootas[row * 2 + 1]),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      s.matchNeedDetailsLine,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12.5, color: Night.muted, height: 1.3),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(99),
                        clipBehavior: Clip.antiAlias,
                        child: Ink(
                          decoration: BoxDecoration(
                            gradient: Night.glowDeep,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: InkWell(
                            key: const ValueKey('match-add'),
                            onTap: () => _add(context, ref),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.add_rounded, color: Colors.white, size: 20),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      s.matchAddDetails,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
