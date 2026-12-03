import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/calendar.dart';
import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../premium/paywall_page.dart';
import 'day_page.dart';

/// Seven days in a row from [start], each with its score. The best day and the day to go slowly are marked (only among
/// days the person can open: a day after tomorrow is for paying users and shows a lock). Opened from the Sunday message.
class WeekPage extends ConsumerWidget {
  const WeekPage({super.key, required this.start});
  final DateTime start; // a calendar date

  /// Where the week begins when opened from the Sunday message: tomorrow on a Sunday, otherwise today.
  static DateTime startFor(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return now.weekday == DateTime.sunday ? today.add(const Duration(days: 1)) : today;
  }

  String _fmt(String pattern, DateTime d, String lang) {
    try {
      return DateFormat(pattern, lang == 'hi' ? 'hi' : 'en').format(d);
    } catch (_) {
      return '${d.day}/${d.month}';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final lang = settings.lang;
    final days = [for (var i = 0; i < 7; i++) DateTime(start.year, start.month, start.day + i)];
    final months = {for (final d in days) (d.year, d.month)};
    final loaded = <CalendarDay>[];
    Object? error;
    var loading = false;
    for (final m in months) {
      ref.watch(calendarProvider(m)).when(
            data: (c) => loaded.addAll(c.days),
            loading: () => loading = true,
            error: (e, _) => error = e,
          );
    }
    final week = [
      for (final d in days)
        for (final c in loaded)
          if (c.date == d) c
    ];

    // The best and the slowest day among the days that can be opened; nothing is marked when they are all alike.
    final open = [for (final d in week) if (!d.locked) d];
    CalendarDay? best, slow;
    if (open.length > 1) {
      best = open.reduce((a, b) => b.score > a.score ? b : a);
      slow = open.reduce((a, b) => b.score < a.score ? b : a);
      if (best.score == slow.score) best = slow = null;
    }

    Widget row(CalendarDay d) {
      final isBest = identical(d, best), isSlow = identical(d, slow);
      final mark = isBest ? Night.teal : isSlow ? Night.rose : null;
      return InkWell(
        key: ValueKey('week-day-${d.date.day}'),
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => d.locked ? const PaywallPage() : DayPage(day: d))),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Night.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: mark ?? Night.line, width: mark == null ? 1 : 1.4),
          ),
          child: Row(children: [
            SizedBox(
              width: 92,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_fmt('EEEE', d.date, lang), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                Text(_fmt('d MMM', d.date, lang), style: const TextStyle(fontSize: 12.5, color: Night.muted)),
              ]),
            ),
            Expanded(
              child: d.locked
                  ? Row(children: [
                      const Icon(Icons.lock_outline_rounded, size: 16, color: Night.muted),
                      const SizedBox(width: 6),
                      Flexible(child: Text(s.premium, style: const TextStyle(fontSize: 13, color: Night.muted))),
                    ])
                  : Row(children: [
                      for (var i = 1; i <= 5; i++)
                        Container(
                          margin: const EdgeInsets.only(right: 5),
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: i <= d.score ? (mark ?? Night.text) : Night.line),
                        ),
                    ]),
            ),
            if (mark != null)
              Flexible(child: Text(isBest ? s.goodDay : s.easyDay, key: ValueKey(isBest ? 'week-best' : 'week-slow'), textAlign: TextAlign.end, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: mark))),
          ]),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Night.night950,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(s.weekAhead, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        child: error != null && week.isEmpty
            ? Center(child: Text(s.loadError, key: const ValueKey('week-error'), style: const TextStyle(color: Night.muted)))
            : loading && week.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [for (final d in week) row(d)]),
      ),
    );
  }
}
