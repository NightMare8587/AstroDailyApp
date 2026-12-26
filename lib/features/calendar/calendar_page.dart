import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../feature_open.dart';
import '../../core/api/calendar.dart';
import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../premium/lock_card.dart';
import '../premium/paywall_page.dart';
import '../../core/api/chat.dart';
import '../today/ask_bar.dart';
import '../today/today_style.dart';
import '../today/widgets.dart' show ScoreRing;
import 'date_check_page.dart';
import 'day_page.dart';
import 'fasts_page.dart';
import 'muhurta_page.dart';
import 'week_page.dart';

const _good = Night.teal;
const _easy = Night.rose;
const _full = Night.gold;
const _newMoon = Night.cyan;

/// The colour that marks a day: a full or new moon, a good day, a go-easy day. Null for an ordinary day.
Color? ringFor(CalendarDay d) => d.moon == 'full' ? _full : d.moon == 'new' ? _newMoon : d.isGood ? _good : d.isEasy ? _easy : null;

/// The small dot under a day number. Locked days have none.
Color? _dotFor(CalendarDay d) => d.locked ? null : (ringFor(d) ?? Night.muted.withValues(alpha: .6));

/// The person's own calendar: the whole month at once, a dot under each day (good, go easy, full moon, new moon), the
/// selected day's summary, and the tools (Muhurta, the week ahead, the date check). Tapping a day selects it; its button
/// opens the day on Today when Today can show it (the next five days), else on its own page.
class CalendarPage extends ConsumerStatefulWidget {
  const CalendarPage({super.key});
  @override
  ConsumerState<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends ConsumerState<CalendarPage> {
  late int _year = DateTime.now().year;
  late int _month = DateTime.now().month;
  late DateTime _selected = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);

  /// Selects [d] and brings its month along.
  void _select(DateTime d) => setState(() {
        _selected = d;
        _year = d.year;
        _month = d.month;
      });

  void _moveMonth(int by) {
    final d = DateTime(_year, _month + by);
    final last = DateTime(d.year, d.month + 1, 0).day;
    _select(DateTime(d.year, d.month, _selected.day > last ? last : _selected.day));
  }

  String _fmt(String pattern, DateTime d, String lang) {
    try {
      return DateFormat(pattern, lang == 'hi' ? 'hi' : 'en').format(d);
    } catch (_) {
      return '${d.year}-${d.month.toString().padLeft(2, '0')}'; // locale data missing: a plain label rather than a crash
    }
  }

  /// Opens [d]: a locked day is the Premium page; one of the next five days is Today at that day; any other day has its own page.
  void _open(CalendarDay d) {
    if (d.locked) {
      PaywallPage.openLocked(context, 'day', source: 'calendar_day');
      return;
    }
    final now = DateTime.now();
    final ahead = d.date.difference(DateTime(now.year, now.month, now.day)).inDays;
    if (ahead >= 0 && ahead <= 4) {
      recordFeatureOpen(context, 'day');
      ref.read(dayOffsetProvider.notifier).set(ahead);
      Navigator.of(context).popUntil((r) => r.isFirst); // back to Today, which now shows that day
      return;
    }
    openFeature(context, 'day', (_) => DayPage(day: d));
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final lang = settings.lang;
    final data = ref.watch(calendarProvider((_year, _month)));
    final today = DateTime.now();
    CalendarDay? dayOf(DateTime d) => ref.watch(calendarProvider((d.year, d.month))).value?.day(d.day);

    // One day: its number, a dot, a ring when selected, a soft fill when it is today.
    Widget cell(CalendarDay d) {
      final date = d.date;
      final isToday = date.year == today.year && date.month == today.month && date.day == today.day;
      final selected = date == _selected;
      final dot = _dotFor(d);
      return GestureDetector(
        key: ValueKey('cal-day-${date.day}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _select(date),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: isToday ? Night.surfaceRaised : null,
            border: selected ? Border.all(color: Night.violet, width: 2) : null,
          ),
          child: Stack(alignment: Alignment.center, children: [
            Column(mainAxisSize: MainAxisSize.min, children: [
              // A day only a paying account can read is dimmed; one row under the calendar says why.
              Text('${date.day}', style: TodayType.body.copyWith(color: d.locked ? Night.muted.withValues(alpha: .5) : Night.text, fontWeight: isToday || selected ? FontWeight.w800 : FontWeight.w500)),
              const SizedBox(height: 4),
              Container(width: 6, height: 6, decoration: BoxDecoration(shape: BoxShape.circle, color: dot ?? Colors.transparent)),
            ]),
            if (d.festivals.isNotEmpty) Positioned(top: 4, right: 6, child: Container(key: ValueKey('cal-fest-${date.day}'), width: 4, height: 4, decoration: const BoxDecoration(shape: BoxShape.circle, color: _full))),
          ]),
        ),
      );
    }

    final monthStart = DateTime(_year, _month);
    final lead = monthStart.weekday % 7; // Mon=1 .. Sun=7 -> Sun=0; Sunday first, like the wall calendar in India
    final weekdays = [for (var i = 0; i < 7; i++) _fmt('EEEEE', DateTime(2024, 1, 7 + i), lang)];

    Widget monthGrid() => KeyedSubtree(
          key: const ValueKey('cal-month-grid'),
          child: data.when(
            loading: () => const SizedBox(height: 240, child: Center(child: CircularProgressIndicator())),
            error: (e, _) => SizedBox(
              height: 240,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(s.loadError, key: const ValueKey('cal-error')),
                TextButton(key: const ValueKey('cal-retry'), onPressed: () => ref.invalidate(calendarProvider((_year, _month))), child: Text(s.retry)),
              ]),
            ),
            data: (m) => GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 4,
              childAspectRatio: 1.05,
              children: [
                for (var i = 0; i < lead; i++) const SizedBox.shrink(),
                for (final d in m.days) cell(d),
              ],
            ),
          ),
        );

    // The month header and the grid. Sideways swipes turn the month.
    final calendarCard = GestureDetector(
      key: const ValueKey('cal-card'),
      onHorizontalDragEnd: (e) {
        final v = e.primaryVelocity ?? 0;
        if (v.abs() > 200) _moveMonth(v < 0 ? 1 : -1);
      },
      child: Column(children: [
        Row(children: [
          IconButton(key: const ValueKey('cal-prev'), onPressed: () => _moveMonth(-1), icon: const Icon(Icons.chevron_left_rounded)),
          Expanded(child: Text(_fmt('MMMM y', monthStart, lang), key: const ValueKey('cal-month'), textAlign: TextAlign.center, style: TodayType.hero)),
          IconButton(key: const ValueKey('cal-next'), onPressed: () => _moveMonth(1), icon: const Icon(Icons.chevron_right_rounded)),
        ]),
        const SizedBox(height: Gap.s),
        Row(children: [for (final w in weekdays) Expanded(child: Text(w, textAlign: TextAlign.center, style: TodayType.label.copyWith(color: Night.muted)))]),
        const SizedBox(height: Gap.s),
        monthGrid(),
      ]),
    );

    Widget legendItem(Color c, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: c)),
          const SizedBox(width: 6),
          Text(text, style: TodayType.caption),
        ]);

    // ---- the summary of the selected day and the way into it
    Widget selectedCard() {
      final d = dayOf(_selected);
      if (d == null) return const SizedBox(height: 120);
      final tags = <String>[
        for (final f in d.festivals) f.of(lang),
        if (d.moon == 'full') s.fullMoon,
        if (d.moon == 'new') s.newMoon,
        if (d.special != null && !(d.moon == 'full' && d.special == 'special_purnima')) s.special(d.special),
      ];
      return TodayCard(
        key: const ValueKey('cal-selected'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_fmt('EEEE, d MMMM', d.date, lang), key: const ValueKey('cal-selected-date'), style: TodayType.caption),
                const SizedBox(height: 4),
                Text('${d.tithiName.of(lang)} · ${d.paksha == 'shukla' ? s.shukla : s.krishna}', style: TodayType.title),
                if (tags.isNotEmpty) ...[
                  const SizedBox(height: Gap.s),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final tg in tags.take(3))
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: Night.surfaceRaised, borderRadius: BorderRadius.circular(99)),
                        child: Text(tg, style: TodayType.caption.copyWith(color: Night.text)),
                      ),
                  ]),
                ],
              ]),
            ),
            if (!d.locked) ScoreRing(score: d.score, label: s.outOf5, size: 84, labelSize: 9),
          ]),
          const SizedBox(height: Gap.m),
          GlowButton(key: const ValueKey('cal-open-day'), label: d.locked ? s.calUnlockDay : s.calSeeDay, onTap: () => _open(d)),
        ]),
      );
    }

    Widget festivalList(CalendarMonth m) {
      final withFestival = [for (final d in m.days) if (d.festivals.isNotEmpty) d];
      if (withFestival.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: Gap.m),
        child: TodayCard(
          key: const ValueKey('cal-festivals'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.festivals, style: TodayType.title),
            for (final d in withFestival)
              InkWell(
                key: ValueKey('cal-fest-row-${d.date.day}'),
                onTap: () => _select(d.date),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    SizedBox(width: 56, child: Text(_fmt('d MMM', d.date, lang), style: TodayType.caption)),
                    Expanded(child: Text(d.festivals.map((f) => f.of(lang)).join(' · '), style: TodayType.body.copyWith(color: Night.text))),
                  ]),
                ),
              ),
          ]),
        ),
      );
    }

    Widget tool(String key, IconData icon, String title, VoidCallback onTap) => Expanded(
          child: TodayCard(
            key: ValueKey(key),
            onTap: onTap,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: Gap.m),
            child: Column(children: [
              Icon(icon, size: 22, color: Night.violet),
              const SizedBox(height: Gap.s),
              Text(title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TodayType.caption.copyWith(color: Night.text, fontWeight: FontWeight.w700)),
            ]),
          ),
        );

    final anyLocked = data.value?.days.any((d) => d.locked) ?? false;

    return StarryBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(s.calendar, style: TodayType.title),
        ),
        bottomNavigationBar: AskPageBar(
          hint: s.askThisDate,
          topic: () {
            final d = dayOf(_selected);
            return AskTopic(
              source: 'calendar',
              label: _fmt('EEEE, d MMMM', _selected, lang),
              note: d == null || d.locked ? '' : '${d.tithiName.en}, ${d.paksha} paksha. AstroDaily scores the day ${d.score} out of 5.${d.festivals.isEmpty ? '' : ' ${d.festivals.map((f) => f.en).join(', ')}.'}',
              starters: s.askStarters('calendar'),
            );
          }(),
        ),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(Gap.m, 4, Gap.m, Gap.l), children: [
            calendarCard,
            const SizedBox(height: Gap.m),
            Wrap(key: const ValueKey('cal-legend'), spacing: Gap.m, runSpacing: Gap.s, children: [
              legendItem(_good, s.goodDay),
              legendItem(_easy, s.easyDay),
              legendItem(_full, s.fullMoon),
              legendItem(_newMoon, s.newMoon),
            ]),
            const SizedBox(height: Gap.m),
            selectedCard(),
            if (anyLocked) ...[
              const SizedBox(height: Gap.m),
              LockCard(key: const ValueKey('cal-unlock'), feature: 'calendar', title: s.calUnlockTitle, line: s.calUnlockLine),
            ],
            const SizedBox(height: Gap.l),
            Text(s.calTools, style: TodayType.label.copyWith(color: Night.muted)),
            const SizedBox(height: Gap.s),
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                tool('open-muhurta', Icons.schedule_rounded, s.muhurta, () => openFeature(context, 'muhurta', (_) => const MuhurtaPage())),
                const SizedBox(width: Gap.s),
                tool('open-week', Icons.view_week_rounded, s.weekAhead, () => openFeature(context, 'week', (_) => WeekPage(start: WeekPage.startFor(DateTime.now())))),
                const SizedBox(width: Gap.s),
                tool('open-datecheck', Icons.event_available_rounded, s.dcShort, () => openFeature(context, 'date_check', (_) => const DateCheckPage())),
              ]),
            ),
            const SizedBox(height: Gap.s),
            TodayCard(
              key: const ValueKey('open-fasts'),
              onTap: () => openFeature(context, 'fasts', (_) => const FastsPage()),
              padding: const EdgeInsets.symmetric(horizontal: Gap.m, vertical: 12),
              child: Row(children: [
                const Icon(Icons.nights_stay_outlined, size: 22, color: Night.gold),
                const SizedBox(width: Gap.m),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.fastsTitle, style: TodayType.body.copyWith(color: Night.text, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(s.fastsCardSub, style: TodayType.caption),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded, size: 20, color: Night.muted),
              ]),
            ),
            if (data.value != null) festivalList(data.value!),
          ]),
        ),
      ),
    );
  }
}
