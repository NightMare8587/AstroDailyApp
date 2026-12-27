import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/match.dart';
import '../../core/api/models.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/auth.dart';
import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../auth/birth_details_page.dart';
import '../auth/launch_screen.dart' show ZodiacRow;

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
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Column(
                                children: [
                                  Container(
                                    width: 74,
                                    height: 74,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Night.surfaceRaised,
                                      border: Border.all(color: Night.violet, width: 2),
                                    ),
                                    alignment: Alignment.center,
                                    child: mySign != null
                                        ? Text(
                                            ZodiacRow.glyphs[mySign - 1],
                                            key: const ValueKey('match-hero-you-glyph'),
                                            style: const TextStyle(
                                              fontFamily: 'ZodiacSymbols',
                                              fontSize: 34,
                                              height: 1.3,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.person_outline_rounded,
                                            key: ValueKey('match-hero-you-fallback'),
                                            size: 30,
                                            color: Colors.white70,
                                          ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    s.matchYou,
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Night.text),
                                  ),
                                ],
                              ),
                              const Padding(
                                padding: EdgeInsets.only(top: 25, left: 16, right: 16),
                                child: Icon(Icons.favorite_rounded, color: Night.rose, size: 22),
                              ),
                              Column(
                                children: [
                                  SizedBox(
                                    width: 74,
                                    height: 74,
                                    child: CustomPaint(
                                      key: const ValueKey('match-hero-them'),
                                      painter: _DashedCirclePainter(color: Night.muted.withValues(alpha: .7)),
                                      child: const Center(
                                        child: Text(
                                          '?',
                                          style: TextStyle(
                                            fontSize: 28,
                                            fontWeight: FontWeight.w500,
                                            color: Color(0xFFB6B1DA),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    s.matchThem,
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Night.muted),
                                  ),
                                ],
                              ),
                            ],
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

class _DashedCirclePainter extends CustomPainter {
  const _DashedCirclePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final radius = (math.min(size.width, size.height) - 2) / 2;
    final center = size.center(Offset.zero);
    const dashes = 28;
    const step = (2 * math.pi) / dashes;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        i * step,
        step * 0.55,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCirclePainter old) => old.color != color;
}

const _partIcons = {
  'varna': Icons.self_improvement_rounded,
  'vashya': Icons.sync_alt_rounded,
  'tara': Icons.star_outline_rounded,
  'yoni': Icons.favorite_border_rounded,
  'graha_maitri': Icons.diversity_1_rounded,
  'gana': Icons.psychology_alt_rounded,
  'bhakoot': Icons.favorite_rounded,
  'nadi': Icons.monitor_heart_outlined,
};

String _points(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

/// The 36-point match between you and one other person: the total, the written summary, and the eight parts with an
/// icon each. Swap puts the other person in the first column of the tables.
class MatchResultPage extends ConsumerStatefulWidget {
  const MatchResultPage({super.key, required this.profile});
  final BirthProfile profile;

  @override
  ConsumerState<MatchResultPage> createState() => _MatchResultPageState();
}

class _MatchResultPageState extends ConsumerState<MatchResultPage> {
  bool _swap = false;

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final lang = settings.lang;
    final key = (widget.profile.id, _swap);
    final match = ref.watch(matchProvider(key));
    return Scaffold(
      backgroundColor: Night.night950,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(s.matchTitle),
        actions: [
          IconButton(
            key: const ValueKey('match-swap'),
            tooltip: s.matchSwap,
            onPressed: () => setState(() => _swap = !_swap),
            icon: const Icon(Icons.swap_horiz_rounded),
          ),
        ],
      ),
      body: StarryBackground(
        child: SafeArea(
          child: match.when(
            loading: () => const Center(child: CircularProgressIndicator(key: ValueKey('match-loading'))),
            error: (_, _) => Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(s.matchFailed, key: const ValueKey('match-failed'), style: const TextStyle(color: Night.muted)),
                const SizedBox(height: 12),
                TextButton(key: const ValueKey('match-retry'), onPressed: () => ref.invalidate(matchProvider(key)), child: Text(s.tryAgain)),
              ]),
            ),
            data: (m) => ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
              _Header(m: m, lang: lang, s: s),
              const SizedBox(height: 14),
              _Summary(match: key, s: s),
              const SizedBox(height: 16),
              for (final p in m.parts) _PartRow(part: p, lang: lang, s: s),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The written summary of the match, built once by the server. A failure here never hides the score.
class _Summary extends ConsumerWidget {
  const _Summary({required this.match, required this.s});
  final (String, bool) match;
  final Strings s;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = ref.watch(matchSummaryProvider(match));
    return Container(
      key: const ValueKey('match-summary'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: Night.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.matchSummaryTitle, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        text.when(
          loading: () => Row(children: [
            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, key: ValueKey('summary-loading'))),
            const SizedBox(width: 10),
            Expanded(child: Text(s.matchSummaryWriting, style: const TextStyle(color: Night.muted, fontSize: 13))),
          ]),
          error: (_, _) => Row(children: [
            Expanded(child: Text(s.matchSummaryFailed, key: const ValueKey('summary-failed'), style: const TextStyle(color: Night.muted, fontSize: 13))),
            TextButton(key: const ValueKey('summary-retry'), onPressed: () => ref.invalidate(matchSummaryProvider(match)), child: Text(s.tryAgain)),
          ]),
          data: (t) => Text(t, key: const ValueKey('summary-text'), style: const TextStyle(fontSize: 14, height: 1.55, color: Color(0xFFD9D5F5))),
        ),
      ]),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.m, required this.lang, required this.s});
  final MatchResult m;
  final String lang;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    Widget person(MatchPerson p, String name) => Expanded(
          child: Column(children: [
            ShaderMask(
              shaderCallback: (r) => Night.glow.createShader(r),
              child: Text(ZodiacRow.glyphs[p.moonSign.number - 1], style: const TextStyle(fontFamily: 'ZodiacSymbols', fontSize: 34, height: 1.4, color: Colors.white)),
            ),
            Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
            Text('${p.moonSign.name.of(lang)} · ${p.nakshatra.name.of(lang)}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: Night.muted)),
          ]),
        );
    return Container(
      key: const ValueKey('match-header'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Night.line),
        gradient: const RadialGradient(colors: [Color(0x803A2B93), Color(0x1A140F3D)], radius: 0.9),
      ),
      child: Column(children: [
        SizedBox(
          width: 150,
          height: 150,
          child: Stack(alignment: Alignment.center, children: [
            CustomPaint(size: const Size(150, 150), painter: _RingPainter(m.total / m.max)),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Text(_points(m.total), key: const ValueKey('match-total'), style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w800, height: 1.05)),
              Text('/ ${m.max}', style: const TextStyle(fontSize: 13, color: Night.muted)),
            ]),
          ]),
        ),
        const SizedBox(height: 10),
        Text(m.bandText.of(lang), key: const ValueKey('match-band'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          person(m.a, m.a.isYou ? s.matchYou : m.a.label),
          const Padding(padding: EdgeInsets.only(top: 14), child: Icon(Icons.favorite_rounded, size: 18, color: Night.rose)),
          person(m.b, m.b.isYou ? s.matchYou : m.b.label),
        ]),
      ]),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.fraction);
  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = rect.deflate(8);
    final track = Paint()..style = PaintingStyle.stroke..strokeWidth = 10..color = const Color(0x22FFFFFF);
    canvas.drawArc(r, 0, math.pi * 2, false, track);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(colors: [Night.cyan, Color(0xFF8B5CF6), Night.rose], startAngle: 0, endAngle: math.pi * 2, transform: GradientRotation(-math.pi / 2)).createShader(rect);
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * fraction.clamp(0.0, 1.0), false, arc);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.fraction != fraction;
}

class _PartRow extends StatelessWidget {
  const _PartRow({required this.part, required this.lang, required this.s});
  final MatchPart part;
  final String lang;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    final full = part.points >= part.max;
    final color = full ? Night.teal : part.points == 0 ? Night.rose : Night.gold;
    return Container(
      key: ValueKey('match-part-${part.key}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: Night.line)),
      child: Row(children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.16)),
          child: Icon(_partIcons[part.key] ?? Icons.circle_outlined, color: color, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(part.name.of(lang), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            Text(part.about.of(lang), style: const TextStyle(fontSize: 12, color: Night.muted)),
            const SizedBox(height: 4),
            Text('${part.a.of(lang)} · ${part.b.of(lang)}', style: const TextStyle(fontSize: 12.5, color: Color(0xFFB9ADFF))),
          ]),
        ),
        const SizedBox(width: 8),
        Text(s.matchPoints.replaceAll('{p}', _points(part.points)).replaceAll('{m}', '${part.max}'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: color)),
      ]),
    );
  }
}
