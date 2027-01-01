import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/calendar.dart';
import '../../core/i18n/strings.dart';
import '../../core/i18n/open_start_strings.dart';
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

    return WeekPanel(
      key: ValueKey('week-day-${day.date.day}'),
      padding: const EdgeInsets.all(17),
      border: Night.violet,
      child: Column(
        key: const ValueKey('week-hero'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            heading.toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Night.muted,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  verdict,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _ScoreRing(score: day.score, color: color, s: s),
            ],
          ),
          const SizedBox(height: 10),
          Text(advice, style: TodayType.bodyStrong),
          const SizedBox(height: 14),
          OutlinedButton(
            key: const ValueKey('week-full-day'),
            onPressed: onOpen,
            style: OutlinedButton.styleFrom(
              foregroundColor: Night.text,
              side: const BorderSide(color: Night.violet),
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              textStyle: const TextStyle(fontWeight: FontWeight.w600),
            ),
            child: Text(action, textAlign: TextAlign.center),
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
  const WeekUnlockCard({
    super.key,
    required this.days,
    required this.lockedCount,
    required this.onDay,
    required this.onUnlock,
  });

  final List<CalendarDay> days;
  final int lockedCount;
  final ValueChanged<CalendarDay> onDay;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final special = {
      for (final day in days) day: weekSpecialDays(day, s).toSet().join(', '),
    };
    final captions = [
      for (final entry in special.entries)
        if (entry.value.isNotEmpty)
          s.weekSpecialCaption(
            formatWeekDate('EEE d', entry.key.date, s.lang),
            entry.value,
          ),
    ];
    return WeekPanel(
      key: const ValueKey('week-unlock-card'),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s.weekRest,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(s.weekLockedDays(lockedCount), style: TodayType.body),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 6.0;
              final available =
                  (constraints.maxWidth - gap * (days.length - 1)) /
                  days.length;
              final tileWidth = math.max(
                available,
                MediaQuery.textScalerOf(context).scale(44),
              );
              return SingleChildScrollView(
                key: const ValueKey('week-remaining-days'),
                scrollDirection: Axis.horizontal,
                child: Row(
                  spacing: gap,
                  children: [
                    for (final day in days)
                      SizedBox(
                        width: tileWidth,
                        child: _DayTile(
                          key: ValueKey('week-day-${day.date.day}'),
                          day: day,
                          special: special[day] ?? '',
                          s: s,
                          onTap: () => onDay(day),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          if (captions.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text.rich(
              key: const ValueKey('week-special-caption'),
              TextSpan(
                children: [
                  const TextSpan(
                    text: '● ',
                    style: TextStyle(color: Night.gold, fontSize: 9),
                  ),
                  TextSpan(text: captions.join(' · ')),
                ],
              ),
              style: TodayType.caption,
            ),
          ],
          const SizedBox(height: 12),
          TextButton(
            key: const ValueKey('week-unlock'),
            onPressed: onUnlock,
            child: Text(s.weekHint),
          ),
        ],
      ),
    );
  }
}

class _DayTile extends StatelessWidget {
  const _DayTile({
    super.key,
    required this.day,
    required this.special,
    required this.s,
    required this.onTap,
  });

  final CalendarDay day;
  final String special;
  final Strings s;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Night.surfaceRaised,
    borderRadius: BorderRadius.circular(14),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 9),
        child: Column(
          children: [
            Text(
              formatWeekDate('EEE', day.date, s.lang),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TodayType.caption,
            ),
            const SizedBox(height: 3),
            Text(
              '${day.date.day}',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w400),
            ),
            const SizedBox(height: 4),
            if (day.locked)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 2),
                child: Icon(
                  Icons.lock_outline_rounded,
                  color: Night.muted,
                  size: 16,
                ),
              )
            else
              Text(
                '${day.score}',
                key: const ValueKey('week-day-score'),
                semanticsLabel: s.weekScore(day.score),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: Night.teal,
                ),
              ),
            const SizedBox(height: 3),
            SizedBox.square(
              dimension: 4,
              child: special.isEmpty
                  ? null
                  : const DecoratedBox(
                      key: ValueKey('week-special-dot'),
                      decoration: BoxDecoration(
                        color: Night.gold,
                        shape: BoxShape.circle,
                      ),
                    ),
            ),
          ],
        ),
      ),
    ),
  );
}
