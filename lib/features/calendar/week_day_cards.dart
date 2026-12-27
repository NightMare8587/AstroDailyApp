import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/calendar.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';

String formatWeekDate(String pattern, DateTime date, String lang) {
  try {
    return DateFormat(pattern, lang == 'hi' ? 'hi' : 'en').format(date);
  } catch (_) {
    return '${date.day}/${date.month}';
  }
}

String _label(CalendarDay day, Strings s) => day.isGood
    ? s.goodDay
    : day.isEasy
    ? s.easyDay
    : s.steadyDay;

Iterable<String> weekSpecialDays(CalendarDay day, Strings s) sync* {
  for (final festival in day.festivals) {
    yield festival.of(s.lang);
  }
  if (day.moon == 'full') yield s.fullMoon;
  if (day.moon == 'new') yield s.newMoon;
  if (day.special != null &&
      !(day.moon == 'full' && day.special == 'special_purnima')) {
    final special = s.special(day.special);
    if (special.isNotEmpty) yield special;
  }
}

String _tags(CalendarDay day, Strings s) {
  final tags = weekSpecialDays(day, s).take(2).toList();
  return tags.isEmpty ? day.tithiName.of(s.lang) : tags.join(' · ');
}

class WeekPanel extends StatelessWidget {
  const WeekPanel({
    super.key,
    required this.child,
    this.border = Night.line,
    this.padding = const EdgeInsets.all(13),
  });
  final Widget child;
  final Color border;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Material(
    color: Night.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: border),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: padding, child: child),
  );
}

class WeekDayList extends ConsumerWidget {
  const WeekDayList({
    super.key,
    required this.days,
    required this.best,
    required this.slow,
    required this.onDay,
  });

  final List<CalendarDay> days;
  final CalendarDay? best;
  final CalendarDay? slow;
  final ValueChanged<CalendarDay> onDay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    return WeekPanel(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, day) in days.indexed) ...[
            if (index > 0) const Divider(height: 1, color: Night.line),
            _WeekDayRow(
              key: ValueKey('week-day-${day.date.day}'),
              day: day,
              s: s,
              mark: day == best
                  ? const ValueKey('week-best')
                  : day == slow
                  ? const ValueKey('week-slow')
                  : null,
              onTap: () => onDay(day),
            ),
          ],
        ],
      ),
    );
  }
}

class _WeekDayRow extends StatelessWidget {
  const _WeekDayRow({
    super.key,
    required this.day,
    required this.s,
    required this.mark,
    required this.onTap,
  });
  final CalendarDay day;
  final Strings s;
  final Key? mark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 42,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${day.date.day}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  formatWeekDate('EEE', day.date, s.lang),
                  style: const TextStyle(color: Night.muted, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!day.locked)
                  Text(
                    _label(day, s),
                    key: mark,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                Text(
                  _tags(day, s),
                  style: const TextStyle(color: Night.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (day.locked)
            const Icon(Icons.lock_outline_rounded, size: 17, color: Night.muted)
          else ...[
            Text(
              '${day.score}',
              key: const ValueKey('week-day-score'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: Night.muted,
            ),
          ],
        ],
      ),
    ),
  );
}
