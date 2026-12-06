import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/calendar.dart';
import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../premium/lock_card.dart';
import '../premium/paywall_page.dart';
import '../today/widgets.dart' show ScoreRing;
import 'date_check_page.dart';
import 'day_page.dart';
import 'muhurta_page.dart';
import 'week_page.dart';

const _good = Night.teal;
const _easy = Night.rose;
const _full = Night.gold;
const _newMoon = Night.cyan;
const _today = Color(0xFF7C6CF0);

Color? ringFor(CalendarDay d) => d.moon == 'full' ? _full : d.moon == 'new' ? _newMoon : d.isGood ? _good : d.isEasy ? _easy : null;

/// The colour of the small dot under a day in the one-week view: good, go-easy, or an ordinary day. Locked days have none.
Color? _dotFor(CalendarDay d) => d.locked ? null : d.score >= 4 ? _good : d.score <= 2 ? _easy : Night.muted.withValues(alpha: .6);

/// The person's own calendar. One card that is a single week and opens out into the whole month (drag down, or tap the
/// handle), with the selected day's card under it. A ring marks a good day, a go-easy day, a full moon or a new moon.
/// Tapping a day selects it; its card opens the day's details.
class CalendarPage extends ConsumerStatefulWidget {
  const CalendarPage({super.key});
  @override
  ConsumerState<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends ConsumerState<CalendarPage> {
  late int _year = DateTime.now().year;
  late int _month = DateTime.now().month;
  late DateTime _selected = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  bool _expanded = false;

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

  void _moveWeek(int weeks) => _select(_selected.add(Duration(days: 7 * weeks)));

  /// The arrows and the swipe step by what is shown: a week when it is one week, a month when it is the month.
  void _step(int by) => _expanded ? _moveMonth(by) : _moveWeek(by);

  String _fmt(String pattern, DateTime d, String lang) {
    try {
      return DateFormat(pattern, lang == 'hi' ? 'hi' : 'en').format(d);
    } catch (_) {
      return '${d.year}-${d.month.toString().padLeft(2, '0')}'; // locale data missing: a plain label rather than a crash
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final lang = settings.lang;
    final data = ref.watch(calendarProvider((_year, _month)));
    final today = DateTime.now();

    // The week can run into the neighbouring month, so each day is looked up in its own month.
    CalendarDay? dayOf(DateTime d) => ref.watch(calendarProvider((d.year, d.month))).value?.day(d.day);

    // A day after tomorrow is for paying users: its page is the Premium page.
    void open(CalendarDay d) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => d.locked ? const PaywallPage() : DayPage(day: d)));

    // Sunday first, like the usual wall calendar in India.
    final weekdays = [for (var i = 0; i < 7; i++) _fmt('E', DateTime(2024, 1, 7 + i), lang)];

    // One day, the same in the week and in the month.
    Widget cell(DateTime date, CalendarDay? d, {required bool withDot}) {
      final ring = d == null ? null : ringFor(d);
      final isToday = date.year == today.year && date.month == today.month && date.day == today.day;
      final selected = date == _selected;
      final locked = d?.locked ?? false;
      final dot = d == null || !withDot ? null : _dotFor(d);
      return Center(
        child: GestureDetector(
          key: ValueKey('cal-day-${date.day}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => _select(date),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isToday ? _today : (selected ? Colors.white.withValues(alpha: .16) : null),
                border: ring == null ? null : Border.all(color: ring, width: 1.6),
              ),
              child: Stack(alignment: Alignment.center, fit: StackFit.expand, children: [
                // A day only a paying account can read is dimmed; one line under the calendar says why.
                Center(child: Text('${date.day}', style: TextStyle(fontSize: 14, fontWeight: isToday || selected ? FontWeight.w800 : FontWeight.w500, color: locked ? Night.muted.withValues(alpha: .55) : null))),
                if (d != null && d.festivals.isNotEmpty)
                  Positioned(bottom: 4, child: Container(key: ValueKey('cal-fest-${date.day}'), width: 4, height: 4, decoration: const BoxDecoration(shape: BoxShape.circle, color: _full))),
              ]),
            ),
            if (withDot) ...[
              const SizedBox(height: 5),
              Container(width: 6, height: 6, decoration: BoxDecoration(shape: BoxShape.circle, color: dot ?? Colors.transparent)),
            ],
          ]),
        ),
      );
    }

    // ---- the one week that holds the selected day
    final weekStart = DateTime(_selected.year, _selected.month, _selected.day - _selected.weekday % 7);
    Widget weekRow() => Row(key: const ValueKey('cal-week'), children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Builder(builder: (_) {
                final d = DateTime(weekStart.year, weekStart.month, weekStart.day + i);
                return cell(d, dayOf(d), withDot: true);
              }),
            ),
        ]);

    // ---- the whole month
    final monthStart = DateTime(_year, _month);
    final lead = monthStart.weekday % 7; // Mon=1 .. Sun=7 -> Sun=0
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
              mainAxisSpacing: 6,
              children: [
                for (var i = 0; i < lead; i++) const SizedBox.shrink(),
                for (final d in m.days) cell(d.date, d, withDot: false),
              ],
            ),
          ),
        );

    final calendarCard = GestureDetector(
      key: const ValueKey('cal-card'),
      // Down opens the week out into the month, up folds it back; sideways turns the week.
      onVerticalDragEnd: (e) {
        final v = e.primaryVelocity ?? 0;
        if (v > 200 && !_expanded) setState(() => _expanded = true);
        if (v < -200 && _expanded) setState(() => _expanded = false);
      },
      onHorizontalDragEnd: (e) {
        final v = e.primaryVelocity ?? 0;
        if (v.abs() > 200) _step(v < 0 ? 1 : -1);
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
        decoration: BoxDecoration(color: Night.surface.withValues(alpha: .92), borderRadius: BorderRadius.circular(24), border: Border.all(color: Night.line)),
        child: Column(children: [
          Row(children: [
            IconButton(key: const ValueKey('cal-prev'), onPressed: () => _step(-1), icon: const Icon(Icons.chevron_left_rounded)),
            Expanded(child: Text(_fmt('MMMM y', monthStart, lang), key: const ValueKey('cal-month'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
            IconButton(key: const ValueKey('cal-next'), onPressed: () => _step(1), icon: const Icon(Icons.chevron_right_rounded)),
          ]),
          const SizedBox(height: 4),
          Row(children: [for (final w in weekdays) Expanded(child: Text(w.toUpperCase(), textAlign: TextAlign.center, style: const TextStyle(fontSize: 10.5, color: Night.muted, fontWeight: FontWeight.w600)))]),
          const SizedBox(height: 8),
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _expanded ? monthGrid() : weekRow(),
          ),
          InkWell(
            key: const ValueKey('cal-toggle'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _expanded = !_expanded),
            child: SizedBox(
              height: 26,
              width: double.infinity,
              child: Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Night.muted.withValues(alpha: .6), borderRadius: BorderRadius.circular(2)))),
            ),
          ),
        ]),
      ),
    );

    // ---- the card for the selected day: its date, tithi, tags and score, and the way into the whole day
    Widget selectedCard() {
      final d = dayOf(_selected);
      if (d == null) return const SizedBox(height: 120);
      final tags = <String>[
        for (final f in d.festivals) f.of(lang),
        if (d.moon == 'full') s.fullMoon,
        if (d.moon == 'new') s.newMoon,
        if (d.special != null && !(d.moon == 'full' && d.special == 'special_purnima')) s.special(d.special),
      ];
      final ring = ringFor(d) ?? Night.violet;
      return Container(
        key: const ValueKey('cal-selected'),
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [ring.withValues(alpha: .28), Night.surface]),
          border: Border.all(color: ring.withValues(alpha: .5)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_fmt('EEEE, d MMMM', d.date, lang), key: const ValueKey('cal-selected-date'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('${d.tithiName.of(lang)} · ${d.paksha == 'shukla' ? s.shukla : s.krishna}', style: const TextStyle(color: Night.muted, fontSize: 13.5)),
                if (tags.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final t in tags.take(3))
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .09), borderRadius: BorderRadius.circular(99)),
                        child: Text(t, style: const TextStyle(fontSize: 12)),
                      ),
                  ]),
                ],
              ]),
            ),
            if (!d.locked) ScoreRing(score: d.score, label: s.outOf5),
          ]),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const ValueKey('cal-open-day'),
              onPressed: () => open(d),
              style: FilledButton.styleFrom(backgroundColor: d.locked ? Night.gold.withValues(alpha: .9) : Colors.white.withValues(alpha: .14), foregroundColor: d.locked ? const Color(0xFF1B1030) : Colors.white, padding: const EdgeInsets.symmetric(vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
              child: Text(d.locked ? s.calUnlockDay : s.calOpenDay),
            ),
          ),
        ]),
      );
    }

    Widget festivalList(CalendarMonth m) {
      final withFestival = [for (final d in m.days) if (d.festivals.isNotEmpty) d];
      if (withFestival.isEmpty) return const SizedBox.shrink();
      return Container(
        key: const ValueKey('cal-festivals'),
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
        decoration: BoxDecoration(color: Night.surface.withValues(alpha: .9), borderRadius: BorderRadius.circular(20), border: Border.all(color: Night.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.festivals, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          for (final d in withFestival)
            InkWell(
              key: ValueKey('cal-fest-row-${d.date.day}'),
              onTap: () => _select(d.date),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  SizedBox(width: 56, child: Text(_fmt('d MMM', d.date, lang), style: const TextStyle(fontSize: 13, color: Night.muted))),
                  Expanded(child: Text(d.festivals.map((f) => f.of(lang)).join(' · '), style: const TextStyle(fontSize: 14))),
                ]),
              ),
            ),
        ]),
      );
    }

    Widget legendItem(Color c, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 12, height: 12, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c, width: 1.6))),
          const SizedBox(width: 6),
          Text(text, style: const TextStyle(fontSize: 12.5, color: Night.muted)),
        ]);

    Widget tile(String key, IconData icon, String title, VoidCallback onTap) => Expanded(
          child: InkWell(
            key: ValueKey(key),
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(color: Night.surface.withValues(alpha: .9), borderRadius: BorderRadius.circular(18), border: Border.all(color: Night.line)),
              child: Row(children: [
                Icon(icon, size: 20, color: Night.violet),
                const SizedBox(width: 10),
                Expanded(child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700))),
              ]),
            ),
          ),
        );

    final anyLocked = data.value?.days.any((d) => d.locked) ?? false;

    return StarryBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(s.calendar, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            calendarCard,
            const SizedBox(height: 12),
            selectedCard(),
            if (anyLocked) ...[
              const SizedBox(height: 12),
              LockCard(key: const ValueKey('cal-unlock'), title: s.calUnlockTitle, line: s.calUnlockLine),
            ],
            const SizedBox(height: 12),
            InkWell(
              key: const ValueKey('open-datecheck'),
              borderRadius: BorderRadius.circular(20),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DateCheckPage())),
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), gradient: Night.glowDeep),
                child: Row(children: [
                  const Icon(Icons.event_available_rounded, color: Colors.white),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.dcCardTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
                      Text(s.dcCardSub, style: const TextStyle(fontSize: 12.5, color: Color(0xFFE6E4FA), height: 1.35)),
                    ]),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Colors.white),
                ]),
              ),
            ),
            const SizedBox(height: 10),
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                tile('open-muhurta', Icons.schedule_rounded, s.muhurta, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MuhurtaPage()))),
                const SizedBox(width: 10),
                tile('open-week', Icons.view_week_rounded, s.weekAhead, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => WeekPage(start: WeekPage.startFor(DateTime.now()))))),
              ]),
            ),
            const SizedBox(height: 12),
            Container(
              key: const ValueKey('cal-legend'),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Night.surface.withValues(alpha: .9), borderRadius: BorderRadius.circular(20), border: Border.all(color: Night.line)),
              child: Wrap(spacing: 18, runSpacing: 8, children: [
                legendItem(_good, s.goodDay),
                legendItem(_easy, s.easyDay),
                legendItem(_full, s.fullMoon),
                legendItem(_newMoon, s.newMoon),
              ]),
            ),
            if (data.value != null) festivalList(data.value!),
          ]),
        ),
      ),
    );
  }
}
