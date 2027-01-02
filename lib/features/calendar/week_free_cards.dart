import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/calendar.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../today/today_style.dart';
import '../today/window_clock.dart';
import 'week_day_cards.dart';

class WeekHero extends ConsumerWidget {
  const WeekHero({super.key, required this.day, required this.onOpen});

  final CalendarDay day;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final now = ref.watch(nowProvider)();
    final today = DateUtils.isSameDay(day.date, now);
    final tomorrow = DateUtils.isSameDay(
      day.date,
      DateTime(now.year, now.month, now.day + 1),
    );
    final date = formatWeekDate('EEE d MMM', day.date, s.lang);
    final heading = today
        ? '${s.today} · $date'
        : tomorrow
        ? '${s.tomorrow} · $date'
        : date;
    final action = today
        ? s.weekTodayInFull
        : tomorrow
        ? s.weekTomorrowInFull
        : s.weekFullDay;
    final (verdict, advice, color) = day.isEasy
        ? (s.goEasyTime, s.weekEasyPlan, Night.rose)
        : day.isGood
        ? (s.goodDay, s.weekGoodPlan, Night.teal)
        : (s.steadyDay, s.weekSteadyPlan, Night.violet);

    return KeyedSubtree(
      key: ValueKey('week-day-${day.date.day}'),
      child: Column(
        key: const ValueKey('week-hero'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(heading, style: TodayType.caption),
                    const SizedBox(height: 4),
                    Text(
                      verdict,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _ScoreRing(score: day.score, color: color, s: s),
            ],
          ),
          const SizedBox(height: 10),
          Text(advice, style: TodayType.bodyStrong),
          const SizedBox(height: 14),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              key: const ValueKey('week-full-day'),
              onPressed: onOpen,
              style: TextButton.styleFrom(
                foregroundColor: Night.text,
                padding: EdgeInsets.zero,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: Text(action, style: TodayType.bodyStrong)),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Night.muted,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScoreRing extends StatelessWidget {
  const _ScoreRing({required this.score, required this.color, required this.s});
  final int score;
  final Color color;
  final Strings s;

  @override
  Widget build(BuildContext context) => Semantics(
    label: s.weekScore(score),
    excludeSemantics: true,
    child: SizedBox.square(
      dimension: 60,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CircularProgressIndicator(
            key: const ValueKey('week-hero-score'),
            value: score.clamp(0, 5) / 5,
            color: color,
            backgroundColor: Night.surfaceRaised,
            strokeWidth: 6,
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$score',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      height: 1,
                    ),
                  ),
                  Text(
                    s.weekScoreDenominator,
                    style: const TextStyle(fontSize: 9, color: Night.muted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class WeekUnlockCard extends ConsumerWidget {
  const WeekUnlockCard({super.key, required this.days, required this.onDay});

  final List<CalendarDay> days;
  final ValueChanged<CalendarDay> onDay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final now = ref.watch(nowProvider)();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    return WeekPanel(
      key: const ValueKey('week-unlock-card'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: Gap.s),
      child: Column(
        key: const ValueKey('week-remaining-days'),
        children: [
          for (final (index, day) in days.indexed) ...[
            if (index > 0) const Divider(height: 1, color: Night.line),
            _DayRow(
              key: ValueKey('week-day-${day.date.day}'),
              day: day,
              dateLabel: DateUtils.isSameDay(day.date, tomorrow)
                  ? s.tomorrow
                  : formatWeekDate('EEE  d', day.date, s.lang),
              special: weekSpecialDays(day, s).toSet().join(', '),
              s: s,
              onTap: () => onDay(day),
            ),
          ],
        ],
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({
    super.key,
    required this.day,
    required this.dateLabel,
    required this.special,
    required this.s,
    required this.onTap,
  });

  final CalendarDay day;
  final String dateLabel;
  final String special;
  final Strings s;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.s),
      child: Row(
        spacing: Gap.s,
        children: [
          Expanded(
            child: Wrap(
              spacing: Gap.s,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(dateLabel, style: TodayType.bodyStrong),
                if (special.isNotEmpty)
                  Text(
                    special,
                    style: TodayType.caption.copyWith(color: Night.gold),
                  ),
              ],
            ),
          ),
          ExcludeSemantics(
            child: SizedBox(
              width: 74,
              child: Row(
                spacing: 3,
                children: [
                  for (var i = 0; i < 5; i++)
                    Expanded(
                      child: Container(
                        height: 5,
                        decoration: BoxDecoration(
                          color: !day.locked && i < day.score
                              ? Night.violet
                              : Night.surfaceRaised,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (day.locked)
            Icon(
              Icons.lock_outline_rounded,
              color: Night.muted,
              size: 16,
              semanticLabel: s.muStillLocked,
            )
          else
            Text(
              '${day.score}',
              key: const ValueKey('week-day-score'),
              semanticsLabel: s.weekScore(day.score),
              style: TodayType.bodyStrong,
            ),
        ],
      ),
    ),
  );
}
