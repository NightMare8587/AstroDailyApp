import 'package:flutter/material.dart';

import '../../core/api/models.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';
import '../feature_open.dart';
import 'today_style.dart';
import 'why_button.dart';
import 'window_clock.dart';

/// Every good and go-easy time of the day, in time order, each with a status: done, now or next.
Future<void> showAllTimes(
  BuildContext context, {
  required DayCard card,
  required DateTime day,
  required DateTime now,
  required Strings s,
  required String cityLabel,
}) {
  recordFeatureOpen(context, 'all_times');
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Night.dusk,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) =>
        _AllTimes(card: card, day: day, now: now, s: s, cityLabel: cityLabel),
  );
}

class _AllTimes extends StatelessWidget {
  const _AllTimes({
    required this.card,
    required this.day,
    required this.now,
    required this.s,
    required this.cityLabel,
  });
  final DayCard card;
  final DateTime day;
  final DateTime now;
  final Strings s;
  final String cityLabel;

  @override
  Widget build(BuildContext context) {
    final best = [for (final w in card.best) DayWindow(w, day)];
    final avoid = [for (final w in card.avoid) DayWindow(w, day)];
    final next =
        day.year == now.year && day.month == now.month && day.day == now.day
        ? nextWindow(best, now)
        : (best.isEmpty
              ? null
              : nextWindow(best, DateTime(day.year, day.month, day.day)));
    final rows = [
      for (final w in best) (w, Night.gold),
      for (final w in avoid) (w, Night.rose),
    ]..sort((a, b) => a.$1.start.compareTo(b.$1.start));
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.m, Gap.m, Gap.m, Gap.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .25),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: Gap.m),
            Text('${s.allTimes} · $cityLabel', style: TodayType.title),
            const SizedBox(height: Gap.s),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final (w, color) in rows)
                    _Row(
                      w: w,
                      color: color,
                      phase: phaseOf(w, now, next),
                      s: s,
                      date: card.date,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.w,
    required this.color,
    required this.phase,
    required this.s,
    required this.date,
  });
  final DayWindow w;
  final Color color;
  final WindowPhase phase;
  final Strings s;
  final String date;

  @override
  Widget build(BuildContext context) {
    final chip = switch (phase) {
      WindowPhase.done => s.windowDone,
      WindowPhase.now => s.windowNow,
      WindowPhase.next => s.nextWindow,
      WindowPhase.later => null,
    };
    return Opacity(
      opacity: phase == WindowPhase.done ? .45 : 1,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Night.line)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 84,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    w.window.start,
                    style: TodayType.bodyStrong.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(w.window.end, style: TodayType.caption),
                ],
              ),
            ),
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    w.label,
                    style: TodayType.bodyStrong.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  WhyButton.dayWindow(
                    s: s,
                    source: 'today',
                    date: date,
                    window: w.window,
                  ),
                ],
              ),
            ),
            if (chip != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: phase == WindowPhase.next
                      ? Night.text
                      : Night.surfaceRaised,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  chip,
                  style: TodayType.caption.copyWith(
                    fontWeight: FontWeight.w700,
                    color: phase == WindowPhase.next
                        ? Night.night950
                        : Night.muted,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
