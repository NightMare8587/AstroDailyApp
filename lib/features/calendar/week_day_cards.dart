import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/calendar.dart';
import '../../core/api/models.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../today/window_clock.dart';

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

String _tags(CalendarDay day, Strings s) {
  final tags = [
    for (final festival in day.festivals) festival.of(s.lang),
    if (day.moon == 'full') s.fullMoon,
    if (day.moon == 'new') s.newMoon,
    if (day.special != null &&
        !(day.moon == 'full' && day.special == 'special_purnima'))
      s.special(day.special),
  ];
  return tags.isEmpty ? day.tithiName.of(s.lang) : tags.take(2).join(' · ');
}

final _heroCardProvider = FutureProvider.autoDispose.family<DayCard, DateTime>((
  ref,
  date,
) {
  final (lang, placeId) = ref.watch(
    settingsProvider.select((s) => (s.lang, s.homePlace?.id)),
  );
  return ref
      .watch(apiClientProvider)
      .myCard(lang: lang, date: date, placeId: placeId);
}, retry: (_, _) => null);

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

class WeekHero extends ConsumerWidget {
  const WeekHero({super.key, required this.day, required this.onOpen});

  final CalendarDay day;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final now = ref.watch(nowProvider)();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final relative = DateUtils.isSameDay(day.date, now)
        ? s.today
        : DateUtils.isSameDay(day.date, tomorrow)
        ? s.tomorrow
        : null;
    final date = formatWeekDate('EEE d MMM', day.date, s.lang);
    final card = ref.watch(_heroCardProvider(day.date)).asData?.value;
    final color = day.isEasy
        ? Night.rose
        : day.isGood
        ? Night.teal
        : Night.violet;

    return WeekPanel(
      key: ValueKey('week-day-${day.date.day}'),
      border: Night.violet,
      child: Column(
        key: const ValueKey('week-hero'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            (relative == null ? date : '$relative · $date').toUpperCase(),
            style: const TextStyle(fontSize: 12, color: Night.muted),
          ),
          const SizedBox(height: 4),
          Text(
            _label(day, s),
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                key: const ValueKey('week-hero-segments'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 5; i++)
                    Container(
                      width: 18,
                      height: 5,
                      margin: const EdgeInsets.only(right: 3),
                      decoration: BoxDecoration(
                        color: i < day.score ? color : Night.surfaceRaised,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                ],
              ),
              Text(
                '${s.weekScore(day.score)} · ${_tags(day, s)}',
                style: const TextStyle(fontSize: 12, color: Night.muted),
              ),
            ],
          ),
          if (card?.dos.firstOrNull case final tip?)
            _Tip(label: s.weekDo, tip: tip, color: Night.teal),
          if (card?.donts.firstOrNull case final tip?)
            _Tip(label: s.weekAvoid, tip: tip, color: Night.rose),
          const SizedBox(height: 4),
          TextButton(
            key: const ValueKey('week-full-day'),
            onPressed: onOpen,
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              alignment: Alignment.centerLeft,
            ),
            child: Text(s.weekFullDay),
          ),
        ],
      ),
    );
  }
}

class _Tip extends StatelessWidget {
  const _Tip({required this.label, required this.tip, required this.color});
  final String label;
  final Suggestion tip;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '${label.toUpperCase()}  ',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),
          TextSpan(text: tip.display),
        ],
      ),
    ),
  );
}

class WeekDayList extends ConsumerWidget {
  const WeekDayList({
    super.key,
    required this.days,
    required this.locked,
    required this.best,
    required this.slow,
    required this.onDay,
  });

  final List<CalendarDay> days;
  final int locked;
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
          if (locked > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Text(
                    s.weekRest,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    s.weekLockedDays(locked),
                    style: const TextStyle(color: Night.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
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

class WeekUnlockButton extends ConsumerWidget {
  const WeekUnlockButton({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: Night.glowDeep,
      borderRadius: BorderRadius.circular(32),
    ),
    child: TextButton(
      key: const ValueKey('week-unlock'),
      style: TextButton.styleFrom(
        foregroundColor: Night.text,
        minimumSize: const Size(0, 48),
      ),
      onPressed: onPressed,
      child: Text(
        ref.watch(settingsProvider).s.weekUnlock,
        textAlign: TextAlign.center,
      ),
    ),
  );
}
