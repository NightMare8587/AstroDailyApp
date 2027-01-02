import 'package:flutter/material.dart';

import '../../core/api/muhurta.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';
import '../today/today_style.dart';
import 'muhurta_labels.dart';
import 'week_day_cards.dart';

class DateCheckPreview extends StatelessWidget {
  const DateCheckPreview({
    super.key,
    required this.check,
    required this.s,
    required this.verdict,
  });

  final DateCheck check;
  final Strings s;
  final String verdict;

  @override
  Widget build(BuildContext context) {
    final rating = check.rating;
    final name = muhurtaRatingName(s, rating);
    final color = ratingColor(rating);
    final rows = [
      if (rating != 'avoid') (Icons.access_time_rounded, s.dcTimes),
      if (rating != 'best') (Icons.calendar_today_outlined, s.dcBetter),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          name,
          key: const ValueKey('dc-rating'),
          style: TodayType.hero.copyWith(fontSize: 38, color: color),
        ),
        const SizedBox(height: Gap.s),
        Text(verdict, style: TodayType.bodyStrong),
        if (check.reason case final reason?) ...[
          const SizedBox(height: 4),
          Text(
            reason.of(s.lang),
            key: const ValueKey('dc-reason'),
            style: TodayType.body,
          ),
        ],
        const SizedBox(height: Gap.m),
        ExcludeSemantics(
          child: Row(
            spacing: 6,
            children: [
              for (final value in ['avoid', 'okay', 'good', 'best'])
                Expanded(
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: value == rating ? color : Night.surfaceRaised,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(s.rateAvoid, style: TodayType.caption),
            Text(s.rateBest, style: TodayType.caption),
          ],
        ),
        const SizedBox(height: Gap.l),
        WeekPanel(
          padding: const EdgeInsets.symmetric(
            horizontal: Gap.m,
            vertical: Gap.s,
          ),
          child: Column(
            children: [
              for (final (index, (icon, label)) in rows.indexed) ...[
                if (index > 0) const Divider(height: 1, color: Night.line),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: Gap.m),
                  child: Row(
                    spacing: Gap.s,
                    children: [
                      Icon(icon, color: Night.cyan, size: 18),
                      Expanded(child: Text(label, style: TodayType.bodyStrong)),
                      const Icon(
                        Icons.lock_outline_rounded,
                        color: Night.muted,
                        size: 16,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
