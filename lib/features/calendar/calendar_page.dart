import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/calendar.dart';
import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../premium/paywall_page.dart';
import 'day_page.dart';
import 'muhurta_page.dart';

const _good = Night.teal;
const _easy = Night.rose;
const _full = Night.gold;
const _newMoon = Night.cyan;

Color? ringFor(CalendarDay d) => d.moon == 'full' ? _full : d.moon == 'new' ? _newMoon : d.isGood ? _good : d.isEasy ? _easy : null;

/// A month grid for the person's own chart. A ring marks a good day, a go-easy day, a full moon or a new moon;
/// tapping a day opens that day's details.
class CalendarPage extends ConsumerStatefulWidget {
  const CalendarPage({super.key});
  @override
  ConsumerState<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends ConsumerState<CalendarPage> {
  late int _year = DateTime.now().year;
  late int _month = DateTime.now().month;

  void _move(int by) {
    final d = DateTime(_year, _month + by);
    setState(() {
      _year = d.year;
      _month = d.month;
    });
  }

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
    final monthStart = DateTime(_year, _month);
    final today = DateTime.now();

    // A day after tomorrow is for paying users: its page is the Premium page.
    void open(CalendarDay d) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => d.locked ? const PaywallPage() : DayPage(day: d)));

    Widget header = Row(children: [
      IconButton(key: const ValueKey('cal-prev'), onPressed: () => _move(-1), icon: const Icon(Icons.chevron_left_rounded)),
      Expanded(child: Text(_fmt('MMMM y', monthStart, lang), key: const ValueKey('cal-month'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
      IconButton(key: const ValueKey('cal-next'), onPressed: () => _move(1), icon: const Icon(Icons.chevron_right_rounded)),
    ]);

    // Sunday first, like the usual wall calendar in India.
    final weekdays = [for (var i = 0; i < 7; i++) _fmt('E', DateTime(2024, 1, 7 + i), lang)];
    final lead = monthStart.weekday % 7; // Mon=1 .. Sun=7 -> Sun=0

    Widget grid(CalendarMonth m) {
      final cells = <Widget>[for (var i = 0; i < lead; i++) const SizedBox.shrink()];
      for (final d in m.days) {
        final ring = ringFor(d);
        final isToday = d.date.year == today.year && d.date.month == today.month && d.date.day == today.day;
        cells.add(Center(
          child: GestureDetector(
            key: ValueKey('cal-day-${d.date.day}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => open(d),
            child: Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isToday ? const Color(0xFF7C6CF0) : null,
                border: ring == null ? null : Border.all(color: ring, width: 1.6),
              ),
              child: Stack(alignment: Alignment.center, fit: StackFit.expand, children: [
                Center(child: Text('${d.date.day}', style: TextStyle(fontSize: 14, fontWeight: isToday ? FontWeight.w800 : FontWeight.w500, color: d.locked ? Night.muted : null))),
                if (d.locked) Positioned(top: 3, right: 3, child: Icon(Icons.lock_outline_rounded, key: ValueKey('cal-lock-${d.date.day}'), size: 9, color: Night.muted.withValues(alpha: .8))),
                if (d.festivals.isNotEmpty)
                  Positioned(bottom: 4, child: Container(key: ValueKey('cal-fest-${d.date.day}'), width: 4, height: 4, decoration: const BoxDecoration(shape: BoxShape.circle, color: _full))),
              ]),
            ),
          ),
        ));
      }
      return GridView.count(crossAxisCount: 7, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 6, children: cells);
    }

    Widget festivalList(CalendarMonth m) {
      final withFestival = [for (final d in m.days) if (d.festivals.isNotEmpty) d];
      if (withFestival.isEmpty) return const SizedBox.shrink();
      return Container(
        key: const ValueKey('cal-festivals'),
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
        decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: Night.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.festivals, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          for (final d in withFestival)
            InkWell(
              key: ValueKey('cal-fest-row-${d.date.day}'),
              onTap: () => open(d),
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

    return Scaffold(
      backgroundColor: Night.night950,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(s.calendar, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        actions: [
          TextButton.icon(
            key: const ValueKey('open-muhurta'),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MuhurtaPage())),
            icon: const Icon(Icons.schedule_rounded, size: 18),
            label: Text(s.muhurta),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          Container(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 14),
            decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: Night.line)),
            child: Column(children: [
              header,
              const SizedBox(height: 6),
              Row(children: [for (final w in weekdays) Expanded(child: Text(w.toUpperCase(), textAlign: TextAlign.center, style: const TextStyle(fontSize: 10.5, color: Night.muted, fontWeight: FontWeight.w600)))]),
              const SizedBox(height: 8),
              data.when(
                loading: () => const SizedBox(height: 240, child: Center(child: CircularProgressIndicator())),
                error: (e, _) => SizedBox(
                  height: 240,
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(s.loadError, key: const ValueKey('cal-error')),
                    TextButton(key: const ValueKey('cal-retry'), onPressed: () => ref.invalidate(calendarProvider((_year, _month))), child: Text(s.retry)),
                  ]),
                ),
                data: grid,
              ),
            ]),
          ),
          const SizedBox(height: 12),
          Container(
            key: const ValueKey('cal-legend'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: Night.line)),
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
    );
  }
}
