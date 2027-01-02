import 'package:flutter/material.dart';

import '../../core/api/muhurta.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';
import 'muhurta_offer_calendar.dart';
import 'muhurta_labels.dart';
import 'window_remind.dart';

class MuhurtaFreePreview extends StatelessWidget {
  const MuhurtaFreePreview({
    super.key,
    required this.day,
    required this.today,
    required this.moreDays,
    this.offer,
    required this.window,
    required this.task,
    required this.s,
  });

  final MuhurtaDay? day;
  final DateTime today;
  final int moreDays;
  final Widget? offer;
  final MuhurtaWindow? window;
  final String task;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    final day = this.day;
    final window = this.window;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (day == null || window == null)
          Padding(
            key: const ValueKey('muhurta-preview-empty'),
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              s.muPreviewEmpty,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w400,
                color: Night.muted,
                height: 1.4,
              ),
            ),
          )
        else
          _FirstDaySection(day: day, window: window, task: task, s: s),
        if (day != null && window != null && moreDays > 0) ...[
          const SizedBox(height: 16),
          MuhurtaOfferCalendar(
            today: today,
            featured: day.date,
            count: moreDays,
            s: s,
          ),
          if (offer case final button?) ...[const SizedBox(height: 12), button],
        ],
      ],
    );
  }
}

class _FirstDaySection extends StatelessWidget {
  const _FirstDaySection({
    required this.day,
    required this.window,
    required this.task,
    required this.s,
  });

  final MuhurtaDay day;
  final MuhurtaWindow window;
  final String task;
  final Strings s;

  String _trimZeroHour(String hhmm) =>
      hhmm.startsWith('0') ? hhmm.substring(1) : hhmm;

  String _heroRange(MuhurtaWindow w) =>
      '${_trimZeroHour(w.start)} – ${_trimZeroHour(w.end)}';

  @override
  Widget build(BuildContext context) {
    final lang = s.lang;
    final date = formatMuhurtaDate('EEEE, d MMMM', day.date, lang);
    final reason = window.reasons.firstOrNull?.of(lang);
    final period = s.muPeriodOfDay(window.localStartHour);
    final subtitle = reason == null || reason.isEmpty
        ? period
        : '$period · $reason';

    return Column(
      key: const ValueKey('muhurta-preview-first'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          s.muNextGoodDay(task),
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w400,
            color: Night.muted,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          date,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w500,
            color: Night.text,
          ),
        ),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _heroRange(window),
              style: const TextStyle(
                fontSize: 40,
                fontWeight: FontWeight.w800,
                color: Night.teal,
                height: 1.08,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w400,
            color: Night.muted,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: WindowRemindButton(
            key: const ValueKey('mu-remind'),
            window: window,
            id:
                8000000 +
                day.date.month * 10000 +
                day.date.day * 100 +
                muhurtaTasks.indexOf(task),
            title: muhurtaTaskName(s, task),
            titleEn: muhurtaTaskName(const Strings('en'), task),
            titleHi: muhurtaTaskName(const Strings('hi'), task),
            label: s.remindMe,
            quiet: true,
          ),
        ),
      ],
    );
  }
}
