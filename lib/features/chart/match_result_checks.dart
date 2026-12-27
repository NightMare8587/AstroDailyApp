import 'package:flutter/material.dart';

import '../../core/api/match.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';
import 'match_result_score.dart';

class MatchResultChecks extends StatelessWidget {
  const MatchResultChecks({
    super.key,
    required this.parts,
    required this.lang,
    required this.s,
    required this.onCheck,
  });

  final List<MatchPart> parts;
  final String lang;
  final Strings s;
  final ValueChanged<MatchPart> onCheck;

  @override
  Widget build(BuildContext context) {
    // The highest-weight checks come first, matching the order of the design.
    final ordered = [...parts]..sort((a, b) => b.max.compareTo(a.max));
    if (ordered.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Highlights(parts: ordered, s: s, lang: lang),
        for (var index = 0; index < ordered.length; index += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _tile(ordered[index])),
                  const SizedBox(width: 8),
                  Expanded(
                    child: index + 1 < ordered.length
                        ? _tile(ordered[index + 1])
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _tile(MatchPart part) => Material(
    key: ValueKey('match-part-${part.key}'),
    color: Night.surface,
    borderRadius: BorderRadius.circular(14),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => onCheck(part),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 6,
              children: [
                Text(
                  part.name.of(lang),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  matchPartScore(part),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: matchPartColor(part),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              matchPartLabel(part, lang),
              style: const TextStyle(fontSize: 11, color: Night.muted),
            ),
            const Spacer(),
            const SizedBox(height: 6),
            MatchScoreBar(part: part),
          ],
        ),
      ),
    ),
  );
}

class _Highlights extends StatelessWidget {
  const _Highlights({required this.parts, required this.s, required this.lang});

  final List<MatchPart> parts;
  final Strings s;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final ranked = [...parts]
      ..sort((a, b) {
        final score = matchFraction(
          b.points,
          b.max,
        ).compareTo(matchFraction(a.points, a.max));
        return score != 0 ? score : b.max.compareTo(a.max);
      });
    final strongest = ranked.where((p) => p.points >= p.max).take(2).toList();
    if (strongest.isEmpty &&
        matchFraction(ranked.first.points, ranked.first.max) >= .5) {
      strongest.add(ranked.first);
    }
    final gaps = parts.where((p) => p.points < p.max).toList()
      ..sort((a, b) {
        final deficit = (b.max - b.points).compareTo(a.max - a.points);
        return deficit != 0 ? deficit : b.max.compareTo(a.max);
      });
    final cards = [
      if (strongest.isNotEmpty)
        _Highlight(
          key: const ValueKey('match-strongest'),
          title: s.matchStrongest,
          text: strongest.map((p) => matchPartLabel(p, lang)).join(' · '),
          color: Night.teal,
        ),
      if (gaps.isNotEmpty)
        _Highlight(
          key: const ValueKey('match-talk-about'),
          title: s.matchTalkAbout,
          text: matchPartLabel(gaps.first, lang),
          color: Night.gold,
        ),
    ];
    if (cards.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: cards.first),
            if (cards.length > 1) ...[
              const SizedBox(width: 8),
              Expanded(child: cards.last),
            ],
          ],
        ),
      ),
    );
  }
}

class _Highlight extends StatelessWidget {
  const _Highlight({
    super.key,
    required this.title,
    required this.text,
    required this.color,
  });

  final String title;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(
      color: Night.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: color.withValues(alpha: .35)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title.toUpperCase(),
          style: TextStyle(
            fontSize: 11,
            color: color,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          text,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}
