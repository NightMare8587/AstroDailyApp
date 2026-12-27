import 'package:flutter/material.dart';

import '../../core/api/chat.dart';
import '../../core/api/match.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';
import 'match_result_copy.dart';

String matchPoints(double value) => value == value.roundToDouble()
    ? value.round().toString()
    : value.toStringAsFixed(1);

String matchPartScore(MatchPart part) =>
    '${matchPoints(part.points)}/${part.max}';

String matchPartLabel(MatchPart part, String lang) =>
    matchCheckCopy[part.key]?.short.of(lang) ?? part.about.of(lang);

AskTopic matchAskTopic(MatchResult match, Strings s, {MatchPart? part}) {
  // Only use the API's score, band and check names. Profile labels and
  // chart-derived values must stay out of the context sent to Dhruv.
  final selected = part == null
      ? ''
      : 'Focus: ${part.key} ${matchPartScore(part)}. ';
  final parts = match.parts
      .map((p) => '${p.key} ${matchPartScore(p)}')
      .join(', ');
  final note =
      '${selected}Total: ${matchPoints(match.total)}/${match.max}. '
      'Band: ${match.bandText.en}. Checks: $parts.';
  return AskTopic(
    source: 'match',
    label: s.matchTitle,
    note: String.fromCharCodes(note.runes.take(600)),
  );
}

double matchFraction(double points, int max) =>
    max > 0 ? (points / max).clamp(0.0, 1.0) : 0;

Color matchPartColor(MatchPart part) {
  if (part.points <= 0) return Night.rose;
  return part.points >= part.max ? Night.teal : Night.gold;
}

class MatchScoreBar extends StatelessWidget {
  const MatchScoreBar({super.key, required this.part});
  final MatchPart part;

  @override
  Widget build(BuildContext context) {
    final fraction = matchFraction(part.points, part.max);
    return ExcludeSemantics(
      child: LinearProgressIndicator(
        value: fraction,
        color: matchPartColor(part),
        backgroundColor: fraction == 0
            ? Night.rose.withValues(alpha: .28)
            : Night.surfaceRaised,
        minHeight: 4,
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }
}
