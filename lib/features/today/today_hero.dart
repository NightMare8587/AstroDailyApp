import 'package:flutter/material.dart';

import '../../core/api/models.dart';
import '../../core/i18n/strings.dart';
import 'today_style.dart';
import 'widgets.dart';

/// The day in one look: the Moon sign, a one-line headline, and the glowing score ring. The headline and the ring are
/// the only large things on the first screen, so the eye lands here first.
class TodayHero extends StatelessWidget {
  const TodayHero({
    super.key,
    required this.card,
    required this.lang,
    required this.personal,
  });
  final DayCard card;
  final String lang;
  final bool personal;

  @override
  Widget build(BuildContext context) {
    final s = Strings(lang);
    final sign = card.rashiName?.of(lang) ?? '';
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                sign.isEmpty ? s.yourDay : s.signCaption(sign),
                key: personal ? const ValueKey('personal-tag') : null,
                style: TodayType.caption,
              ),
              const SizedBox(height: Gap.s),
              Text(
                s.headline(card.score),
                key: const ValueKey('today-headline'),
                style: TodayType.hero,
              ),
            ],
          ),
        ),
        const SizedBox(width: Gap.m),
        ScoreRing(score: card.score, label: s.outOf5, inlineLabel: s.scoreInline(card.score), size: 88, labelSize: 10),
      ],
    );
  }
}
