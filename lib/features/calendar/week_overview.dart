import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/calendar.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import 'week_day_cards.dart';

class WeekOverview extends ConsumerWidget {
  const WeekOverview({
    super.key,
    required this.days,
    required this.best,
    required this.slow,
  });
  final List<CalendarDay> days;
  final CalendarDay? best;
  final CalendarDay? slow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final bestDay = best;
    final slowDay = slow;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WeekPanel(
          key: const ValueKey('week-glance'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Text(
                    '${formatWeekDate('d MMM', days.first.date, s.lang)} – ${formatWeekDate('d MMM', days.last.date, s.lang)}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    s.weekScoreScale,
                    style: const TextStyle(color: Night.muted, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final day in days)
                    Expanded(
                      child: _Bar(
                        key: ValueKey('week-bar-${day.date.day}'),
                        score: day.score,
                        color: day == bestDay
                            ? Night.teal
                            : day == slowDay
                            ? Night.rose
                            : Night.violet,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final day in days)
                    Expanded(
                      child: Text(
                        formatWeekDate('EEE', day.date, s.lang),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Night.muted,
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        if (bestDay != null && slowDay != null) ...[
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _Highlight(
                    key: const ValueKey('week-best-card'),
                    title: s.weekBestDay,
                    date: formatWeekDate('EEEE', bestDay.date, s.lang),
                    tip: s.weekBestTip,
                    color: Night.teal,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Highlight(
                    key: const ValueKey('week-slow-card'),
                    title: s.goEasyTime,
                    date: formatWeekDate('EEEE', slowDay.date, s.lang),
                    tip: s.weekEasyTip,
                    color: Night.rose,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({super.key, required this.score, required this.color});
  final int score;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        '$score',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
      Container(
        height: score.clamp(0, 5) * 13.0,
        margin: const EdgeInsets.fromLTRB(3, 3, 3, 0),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(5),
        ),
      ),
    ],
  );
}

class _Highlight extends StatelessWidget {
  const _Highlight({
    super.key,
    required this.title,
    required this.date,
    required this.tip,
    required this.color,
  });
  final String title;
  final String date;
  final String tip;
  final Color color;

  @override
  Widget build(BuildContext context) => WeekPanel(
    border: color.withValues(alpha: .48),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title.toUpperCase(),
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(date, style: const TextStyle(fontWeight: FontWeight.w800)),
        Text(tip, style: const TextStyle(fontSize: 12, color: Night.muted)),
      ],
    ),
  );
}
