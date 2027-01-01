import 'package:flutter/material.dart';

import '../../core/api/muhurta.dart';
import '../../core/i18n/strings.dart';
import '../../core/i18n/open_start_strings.dart';
import '../../core/theme/tokens.dart';
import '../premium/premium_hint.dart';
import 'muhurta_labels.dart';
import 'window_remind.dart';

class MuhurtaFreePreview extends StatelessWidget {
  const MuhurtaFreePreview({
    super.key,
    required this.data,
    required this.window,
    required this.task,
    required this.now,
    required this.s,
  });

  final MuhurtaPreview data;
  final MuhurtaWindow? window;
  final String task;
  final DateTime now;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    final day = data.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (day == null)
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
          _FirstDaySection(
            day: day,
            window: window,
            task: task,
            now: now,
            s: s,
          ),
        const SizedBox(height: 16),
        PremiumHint(key: const ValueKey('muhurta-preview-unlock'),
          label: s.goodTimingsHint, source: 'muhurta'),

      ],
    );
  }
}

class _FirstDaySection extends StatelessWidget {
  const _FirstDaySection({
    required this.day,
    required this.window,
    required this.task,
    required this.now,
    required this.s,
  });

  final MuhurtaDay day;
  final MuhurtaWindow? window;
  final String task;
  final DateTime now;
  final Strings s;

  String _trimZeroHour(String hhmm) =>
      hhmm.startsWith('0') ? hhmm.substring(1) : hhmm;

  String _heroRange(MuhurtaWindow w) =>
      '${_trimZeroHour(w.start)} – ${_trimZeroHour(w.end)}';

  @override
  Widget build(BuildContext context) {
    final lang = s.lang;
    final date = formatMuhurtaDate('EEEE, d MMMM', day.date, lang);
    final time = window;
    final reason = time?.reasons.firstOrNull?.of(lang);
    final period = time == null ? '' : s.muPeriodOfDay(time.startAt.hour);
    final subtitle = time == null
        ? null
        : (reason == null || reason.isEmpty)
            ? period
            : (period.isEmpty ? reason : '$period · $reason');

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
        if (time == null)
          Text(
            s.muhurtaNoWindow,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w400,
              color: Night.muted,
            ),
          )
        else ...[
          Text(
            _heroRange(time),
            style: const TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.w800,
              color: Night.teal,
              height: 1.08,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          if (subtitle != null) ...[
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
          ],
          if (time.startAt.isAfter(now)) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: WindowRemindButton(
                key: const ValueKey('mu-remind'),
                window: time,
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
        ],
      ],
    );
  }
}
