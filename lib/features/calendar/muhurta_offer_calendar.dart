import 'package:flutter/material.dart';

import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';
import '../today/today_style.dart';
import 'muhurta_labels.dart';
import 'week_day_cards.dart';

class MuhurtaOfferCalendar extends StatelessWidget {
  const MuhurtaOfferCalendar({
    super.key,
    required this.today,
    required this.featured,
    required this.count,
    required this.s,
  });

  final DateTime today;
  final DateTime featured;
  final int count;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    final monthStart = DateTime(today.year, today.month, today.day);
    final offset = monthStart.weekday - 1;
    const days = 30;
    DateTime dateAt(int i) => DateTime(today.year, today.month, today.day + i);
    return WeekPanel(
      padding: const EdgeInsets.all(Gap.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.muPreviewMore(count),
                  style: TodayType.bodyStrong,
                ),
              ),
              const Icon(
                Icons.lock_outline_rounded,
                color: Night.muted,
                size: 16,
              ),
            ],
          ),
          Text(s.muPreviewAhead, style: TodayType.caption),
          const SizedBox(height: Gap.s),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Text(
                    formatMuhurtaDate('EEEEE', dateAt(i - offset), s.lang),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: TodayType.caption,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          for (var row = 0; row * 7 < offset + days; row++)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: _PreviewDate(
                      date:
                          row * 7 + col < offset ||
                              row * 7 + col >= offset + days
                          ? null
                          : dateAt(row * 7 + col - offset),
                      featured: featured,
                      s: s,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _PreviewDate extends StatelessWidget {
  const _PreviewDate({
    required this.date,
    required this.featured,
    required this.s,
  });
  final DateTime? date;
  final DateTime featured;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    final day = date;
    if (day == null) return const SizedBox.shrink();
    final lit = DateUtils.isSameDay(day, featured);
    return Column(
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 27, minWidth: 27),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: lit ? Night.teal : null,
          ),
          child: Text(
            '${day.day}',
            style: TodayType.caption.copyWith(
              color: lit ? Night.night950 : Night.muted,
            ),
          ),
        ),
        if (day.day == 1)
          Text(
            formatMuhurtaDate('MMM', day, s.lang),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TodayType.caption,
          ),
      ],
    );
  }
}
