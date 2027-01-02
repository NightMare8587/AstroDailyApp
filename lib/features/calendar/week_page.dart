import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/calendar.dart';
import '../../core/api/chat.dart';
import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../feature_open.dart';
import '../premium/paywall_page.dart';
import '../premium/premium_button.dart';
import '../../core/i18n/open_start_strings.dart';
import 'calendar_offer_footer.dart';
import '../today/ask_bar.dart';
import 'day_page.dart';
import 'week_day_cards.dart';
import 'week_free_cards.dart';
import 'week_overview.dart';

/// Seven calendar days starting on [start], with detail for the days the account can open.
class WeekPage extends ConsumerWidget {
  const WeekPage({super.key, required this.start});
  final DateTime start;

  static DateTime startFor(DateTime now) => DateTime(
    now.year,
    now.month,
    now.day + (now.weekday == DateTime.sunday ? 1 : 0),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final dates = [
      for (var i = 0; i < 7; i++)
        DateTime(start.year, start.month, start.day + i),
    ];
    final months = {for (final date in dates) (date.year, date.month)};
    final loaded = [
      for (final month in months) ref.watch(calendarProvider(month)),
    ];
    final days = {
      for (final month in loaded)
        for (final day in month.value?.days ?? const <CalendarDay>[])
          day.date: day,
    };
    final loading = loaded.any((month) => month.isLoading);
    final week = [for (final date in dates) ?days[date]];
    final ready = !loading && week.length == dates.length;
    final open = [
      for (final day in week)
        if (!day.locked) day,
    ];
    CalendarDay? best, slow;
    if (open.length > 1) {
      best = open.reduce((a, b) => b.score > a.score ? b : a);
      slow = open.reduce((a, b) => b.score < a.score ? b : a);
      if (best.score == slow.score) best = slow = null;
    }

    final lockedDate = week.where((day) => day.locked).firstOrNull?.date;
    final offer = ready && lockedDate != null
        ? PremiumButton(
            key: const ValueKey('week-unlock'),
            label: s.weekHint,
            onTap: () => _unlock(context, lockedDate),
          )
        : null;
    final pin = pinCalendarOffer(context);
    return StarryScaffold(
      title: Text(
        s.weekAhead,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
      bottomNavigationBar: ready
          ? CalendarOfferFooter(
              offer: pin ? offer : null,
              ask: AskPageBar(
                hint: s.askMyWeek,
                topic: AskTopic(
                  source: 'week',
                  label: s.weekTopic,
                  note: [
                    for (final day in open)
                      '${formatWeekDate('EEE d MMM', day.date, 'en')} ${day.score}',
                    if (best != null)
                      'best ${formatWeekDate('EEE', best.date, 'en')}',
                    if (slow != null)
                      'slowest ${formatWeekDate('EEE', slow.date, 'en')}',
                  ].join(', '),
                  starters: s.askStarters('week'),
                ),
              ),
            )
          : null,
      body: loading
          ? const Center(
              child: CircularProgressIndicator(key: ValueKey('week-loading')),
            )
          : ready
          ? _week(
              context,
              week,
              open.firstOrNull,
              best,
              slow,
              pin ? null : offer,
            )
          : Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      s.loadError,
                      key: const ValueKey('week-error'),
                      textAlign: TextAlign.center,
                    ),
                    TextButton(
                      onPressed: () {
                        for (final month in months) {
                          ref.invalidate(calendarProvider(month));
                        }
                      },
                      child: Text(s.retry),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _week(
    BuildContext context,
    List<CalendarDay> week,
    CalendarDay? firstOpen,
    CalendarDay? best,
    CalendarDay? slow,
    Widget? offer,
  ) {
    void openDay(CalendarDay day) =>
        openFeature(context, 'day', (_) => DayPage(day: day));

    final locked = week.where((day) => day.locked).length;
    final hero = locked > 0 ? firstOpen : null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      children: [
        if (hero != null) ...[
          WeekHero(day: hero, onOpen: () => openDay(hero)),
          const SizedBox(height: 10),
        ],
        if (locked == 0) ...[
          WeekOverview(days: week, best: best, slow: slow),
          const SizedBox(height: 10),
        ],
        if (locked > 0)
          WeekUnlockCard(
            days: [
              for (final day in week)
                if (day != hero) day,
            ],
            onDay: (day) =>
                day.locked ? _unlock(context, day.date) : openDay(day),
          )
        else
          WeekDayList(days: week, best: best, slow: slow, onDay: openDay),
        if (offer != null) ...[const SizedBox(height: 12), offer],
      ],
    );
  }

  void _unlock(BuildContext context, DateTime date) =>
      PaywallPage.openLocked(context, 'day', source: 'week_day', date: date);
}
