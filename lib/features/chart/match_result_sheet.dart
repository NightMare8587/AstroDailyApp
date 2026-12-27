import 'package:flutter/material.dart';

import '../../core/api/match.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';
import 'match_result_copy.dart';
import 'match_result_score.dart';

Future<T?> showMatchSheet<T>(BuildContext context, WidgetBuilder builder) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Night.surface,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * .86,
      maxWidth: 640,
    ),
    builder: (context) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
        child: builder(context),
      ),
    ),
  );
}

class MatchDetailSheet extends StatelessWidget {
  const MatchDetailSheet({
    super.key,
    required this.match,
    required this.part,
    required this.lang,
    required this.s,
  });

  final MatchResult match;
  final MatchPart part;
  final String lang;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    final copy = matchCheckCopy[part.key];
    final score = s.matchPoints
        .replaceFirst('{p}', matchPoints(part.points))
        .replaceFirst('{m}', '${part.max}');
    final meaning = switch (part.points) {
      <= 0 => copy?.zero,
      _ when part.points >= part.max => copy?.full,
      _ => copy?.partial,
    };
    return Column(
      key: ValueKey('match-detail-${part.key}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          children: [
            Text(
              part.name.of(lang),
              style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
            ),
            Text(
              score,
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w800,
                color: matchPartColor(part),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(part.about.of(lang), style: const TextStyle(color: Night.muted)),
        const SizedBox(height: 10),
        MatchScoreBar(part: part),
        const SizedBox(height: 18),
        _DetailSection(
          title: s.matchLooksAt,
          text: copy?.looksAt.of(lang) ?? part.about.of(lang),
        ),
        const SizedBox(height: 14),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _personValue(match.a, part.a.of(lang))),
              const SizedBox(width: 8),
              Expanded(child: _personValue(match.b, part.b.of(lang))),
            ],
          ),
        ),
        if (meaning != null) ...[
          const SizedBox(height: 18),
          _DetailSection(
            title: s.matchScoreMeaning.replaceFirst('{score}', score),
            text: meaning.of(lang),
          ),
        ],
        if (copy != null) ...[
          const SizedBox(height: 18),
          _DetailSection(
            title: s.matchTryTogether,
            text: copy.tryTogether.of(lang),
          ),
        ],
        const SizedBox(height: 20),
        MatchActionButton(
          label: s.matchAskThis,
          primary: true,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }

  Widget _personValue(MatchPerson person, String value) => Container(
    decoration: BoxDecoration(
      color: Night.surfaceRaised,
      borderRadius: BorderRadius.circular(14),
    ),
    padding: const EdgeInsets.all(10),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          '${person.isYou ? s.matchYou : person.label} · ${person.nakshatra.name.of(lang)}',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Night.muted, fontSize: 12),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );
}

class _DetailSection extends StatelessWidget {
  const _DetailSection({required this.title, required this.text});
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title.toUpperCase(),
        style: const TextStyle(
          color: Night.muted,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 5),
      Text(text, style: const TextStyle(fontSize: 14, height: 1.45)),
    ],
  );
}

class MatchActionButton extends StatelessWidget {
  const MatchActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.primary = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final style = TextButton.styleFrom(
      foregroundColor: Night.text,
      minimumSize: const Size(0, 50),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      shape: const StadiumBorder(),
      side: primary ? null : const BorderSide(color: Night.violet),
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: primary && onPressed != null ? Night.glowDeep : null,
        borderRadius: BorderRadius.circular(50),
      ),
      child: TextButton(
        onPressed: onPressed,
        style: style,
        child: Text(label, textAlign: TextAlign.center),
      ),
    );
  }
}
