import 'package:flutter/material.dart';

import '../../core/api/muhurta.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';
import '../premium/paywall_page.dart';
import '../today/today_style.dart';
import 'muhurta_labels.dart';
import 'window_remind.dart';

void unlockMuhurta(BuildContext context) {
  PaywallPage.openLocked(context, 'muhurta');
}

/// Pinned primary CTA shown above the Ask bar for a free account on Muhurta.
class MuhurtaUnlockBar extends StatelessWidget {
  const MuhurtaUnlockBar({super.key, required this.s});
  final Strings s;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
    child: GlowButton(
      key: const ValueKey('muhurta-preview-unlock'),
      label: s.muPreviewUnlock,
      fontWeight: FontWeight.w600,
      onTap: () => unlockMuhurta(context),
    ),
  );
}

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
    final second = data.second;
    final lockedRows = <MuhurtaLockedRow>[
      if (data.bestAhead)
        MuhurtaLockedRow(
          key: const ValueKey('muhurta-preview-best-ahead'),
          gold: true,
          richLabel: TextSpan(
            children: [
              TextSpan(text: s.muBestMonthPrefix),
              TextSpan(
                text: s.muBestMonthWord,
                style: const TextStyle(color: Night.gold),
              ),
              TextSpan(text: s.muBestMonthSuffix),
            ],
          ),
        ),
      if (second != null)
        MuhurtaLockedRow(
          key: const ValueKey('muhurta-preview-second'),
          label: s.muTimeForDate(
            formatMuhurtaDate('EEEE, d MMMM', second.date, s.lang),
          ),
        ),
      if (data.moreCount > 0)
        MuhurtaLockedRow(label: s.muPreviewMore(data.moreCount)),
      MuhurtaLockedRow(label: s.muLockedChoghadiyaRahu),
    ];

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
        const Divider(height: 1, color: Night.line),
        const SizedBox(height: 18),
        MuhurtaLockedList(
          key: const ValueKey('muhurta-preview-premium'),
          s: s,
          rows: lockedRows,
        ),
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
    final subtitle = time == null
        ? null
        : (reason == null || reason.isEmpty)
            ? s.muPeriodOfDay(time.startAt.hour)
            : '${s.muPeriodOfDay(time.startAt.hour)} · $reason';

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

class MuhurtaLockedRow {
  const MuhurtaLockedRow({
    this.key,
    this.label,
    this.richLabel,
    this.gold = false,
  });

  final Key? key;
  final String? label;
  final InlineSpan? richLabel;
  final bool gold;
}

class MuhurtaLockedList extends StatelessWidget {
  const MuhurtaLockedList({
    super.key,
    required this.s,
    required this.rows,
  });

  final Strings s;
  final List<MuhurtaLockedRow> rows;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          s.muStillLocked,
          style: const TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w600,
            color: Night.text,
          ),
        ),
        const SizedBox(height: 6),
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const Divider(height: 1, color: Night.line),
          InkWell(
            key: rows[i].key,
            onTap: () => unlockMuhurta(context),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: rows[i].richLabel != null
                        ? Text.rich(
                            TextSpan(
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w400,
                                color: Night.text,
                              ),
                              children: [rows[i].richLabel!],
                            ),
                          )
                        : Text(
                            rows[i].label ?? '',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w400,
                              color: Night.text,
                            ),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 18,
                    color: rows[i].gold ? Night.gold : Night.muted,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Shared locked-features list used on the 403 fallback state.
class MuhurtaPremiumInfo extends StatelessWidget {
  const MuhurtaPremiumInfo({super.key, required this.s});
  final Strings s;

  @override
  Widget build(BuildContext context) => MuhurtaLockedList(
    s: s,
    rows: [
      MuhurtaLockedRow(label: s.muLockedA),
      MuhurtaLockedRow(label: s.muLockedChoghadiyaRahu),
    ],
  );
}
