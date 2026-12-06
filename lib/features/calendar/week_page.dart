import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/calendar.dart';
import '../../core/api/chat.dart';
import '../ask/ask_screen.dart';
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

    String? tags(CalendarDay d) {
      final parts = <String>[
        for (final f in d.festivals) f.of(lang),
        if (d.moon == 'full') s.fullMoon,
        if (d.moon == 'new') s.newMoon,
        if (d.special != null && !(d.moon == 'full' && d.special == 'special_purnima')) s.special(d.special),
        if (d.festivals.isEmpty && d.moon == null && d.special == null) d.tithiName.of(lang),
      ];
      return parts.isEmpty ? null : parts.take(2).join(' · ');
    }

    // What the guide is told about this week: each open day and its score, and which are best and slowest.
    AskTopic askTopic() => AskTopic(
          source: 'week',
          label: 'The week ahead',
          note: [
            for (final d in week) if (!d.locked) '${_fmt('EEE d MMM', d.date, 'en')} ${d.score}',
            if (best != null) 'best ${_fmt('EEE', best.date, 'en')}',
            if (slow != null) 'slowest ${_fmt('EEE', slow.date, 'en')}',
          ].join(', '),
          starters: s.askStarters('week'),
        );

    // The week at a glance: one bar a day, the best day lit teal and the day to go slowly rose.
    Widget glance() {
      Widget bar(CalendarDay d) {
        final isBest = identical(d, best), isSlow = identical(d, slow);
        final color = isBest ? Night.teal : isSlow ? Night.rose : (d.locked ? Night.line : Night.violet.withValues(alpha: .55));
        return Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
            Container(
              height: d.locked ? 16 : 14.0 + d.score * 12,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
            ),
            const SizedBox(height: 6),
            Text(_fmt('E', d.date, lang), style: TextStyle(fontSize: 11.5, color: isBest || isSlow ? color : Night.muted, fontWeight: isBest || isSlow ? FontWeight.w700 : FontWeight.w500)),
          ]),
        );
      }

      Widget chip(Color c, String label, CalendarDay d) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: c.withValues(alpha: .14), borderRadius: BorderRadius.circular(99)),
            child: Text('$label · ${_fmt('EEEE', d.date, lang)}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c)),
          );

      return Container(
        key: const ValueKey('week-glance'),
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Night.line),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF241E55), Color(0xFF14122E)]),
        ),
        child: Column(children: [
          SizedBox(height: 100, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [for (final d in week) bar(d)])),
          if (best != null && slow != null) ...[
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [chip(Night.teal, s.goodDay, best), chip(Night.rose, s.easyDay, slow)]),
          ],
        ]),
      );
    }

    Widget row(CalendarDay d) {
      final isBest = identical(d, best), isSlow = identical(d, slow);
      final mark = isBest ? Night.teal : isSlow ? Night.rose : null;
      final accent = mark ?? Night.violet;
      final label = d.locked ? null : (isBest || d.isGood) ? s.goodDay : (isSlow || d.isEasy) ? s.easyDay : s.steadyDay;
      final sub = tags(d);
      return InkWell(
        key: ValueKey('week-day-${d.date.day}'),
        borderRadius: BorderRadius.circular(20),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => d.locked ? const PaywallPage() : DayPage(day: d))),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
          decoration: BoxDecoration(
            color: Night.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: mark ?? Night.line, width: mark == null ? 1 : 1.4),
          ),
          child: Row(children: [
            Container(
              width: 56,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(color: accent.withValues(alpha: d.locked ? .08 : .18), borderRadius: BorderRadius.circular(14)),
              child: Column(children: [
                Text('${d.date.day}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: d.locked ? Night.muted : Night.text, height: 1.1)),
                Text(_fmt('E', d.date, lang), style: const TextStyle(fontSize: 11.5, color: Night.muted)),
              ]),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_fmt('EEEE', d.date, lang), style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: d.locked ? Night.muted : Night.text)),
                if (label != null)
                  Text(label, key: isBest ? const ValueKey('week-best') : isSlow ? const ValueKey('week-slow') : null, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: mark ?? Night.muted)),
                if (sub != null) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: Night.muted)),
              ]),
            ),
            const SizedBox(width: 10),
            if (d.locked)
              const Icon(Icons.lock_outline_rounded, size: 20, color: Night.muted)
            else
              SizedBox(
                width: 40,
                height: 40,
                child: Stack(alignment: Alignment.center, children: [
                  CircularProgressIndicator(value: d.score / 5, strokeWidth: 3.5, backgroundColor: Night.line, color: accent),
                  Text('${d.score}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: mark ?? Night.text)),
                ]),
              ),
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
                : ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
                    glance(),
                    if (week.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 14), child: Align(alignment: Alignment.centerLeft, child: AskAboutButton(topic: askTopic()))),
                    for (final d in week) row(d),
                  ]),
      ),
    );
  }
}
