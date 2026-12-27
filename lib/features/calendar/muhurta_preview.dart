import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../core/api/muhurta.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';
import '../premium/paywall_page.dart';
import '../today/today_style.dart';
import 'muhurta_labels.dart';
import 'window_remind.dart';

void unlockMuhurta(BuildContext context) =>
    PaywallPage.openLocked(context, 'muhurta');

class MuhurtaUnlockBar extends StatelessWidget {
  const MuhurtaUnlockBar({super.key, required this.s});
  final Strings s;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: Color(0xE607061A),
      border: Border(top: BorderSide(color: Night.line)),
    ),
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
    child: GlowButton(
      key: const ValueKey('muhurta-preview-unlock'),
      label: s.muPreviewUnlock,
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
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (data.first case final first?)
        _FirstDay(day: first, window: window, task: task, now: now, s: s)
      else
        TodayCard(
          key: const ValueKey('muhurta-preview-empty'),
          child: Text(s.muPreviewEmpty, style: TodayType.bodyStrong),
        ),
      if (data.second case final second?) ...[
        const SizedBox(height: 10),
        _SecondDay(date: second.date, rating: second.rating, s: s),
      ],
      if (data.bestAhead) ...[
        const SizedBox(height: 10),
        _PreviewCard(
          key: const ValueKey('muhurta-preview-best-ahead'),
          border: Night.gold.withValues(alpha: .5),
          onTap: () => unlockMuhurta(context),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.muPreviewBest, style: TodayType.title),
                    Text(s.muPreviewAhead, style: TodayType.body),
                  ],
                ),
              ),
              const SizedBox(width: Gap.s),
              const Icon(
                Icons.lock_outline_rounded,
                size: 19,
                color: Night.gold,
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 10),
      MuhurtaPremiumInfo(s: s, moreCount: data.moreCount),
    ],
  );
}

class _FirstDay extends StatelessWidget {
  const _FirstDay({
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

  @override
  Widget build(BuildContext context) {
    final time = window;
    return _PreviewCard(
      key: const ValueKey('muhurta-preview-first'),
      border: Night.teal,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: Gap.s,
              runSpacing: 4,
              children: [
                Text(
                  s.muPreviewTitle.toUpperCase(),
                  style: TodayType.caption.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                _Rating(rating: day.rating, s: s, color: Night.teal),
              ],
            ),
          ),
          const SizedBox(height: Gap.s),
          Text(
            formatMuhurtaDate('EEE, d MMM', day.date, s.lang),
            style: TodayType.hero,
          ),
          const SizedBox(height: Gap.s),
          if (time == null)
            Text(s.muhurtaNoWindow, style: TodayType.body)
          else ...[
            _TimeRow(
              label: s.muPreviewTime,
              value: Text(
                time.range,
                key: const ValueKey('muhurta-preview-window'),
                style: TodayType.title,
                textAlign: TextAlign.end,
              ),
            ),
            if (time.reasons.firstOrNull case final reason?)
              Padding(
                padding: const EdgeInsets.only(top: Gap.s),
                child: Text(reason.of(s.lang), style: TodayType.body),
              ),
            if (time.startAt.isAfter(now)) ...[
              const SizedBox(height: Gap.s),
              WindowRemindButton(
                key: const ValueKey('mu-remind'),
                window: time,
                // Keep the timestamp and task in the id so different event windows can coexist.
                id:
                    100000000 +
                    (time.startAt.millisecondsSinceEpoch ~/ 60000) *
                        muhurtaTasks.length +
                    muhurtaTasks.indexOf(task),
                title: muhurtaTaskName(s, task),
                titleEn: muhurtaTaskName(const Strings('en'), task),
                titleHi: muhurtaTaskName(const Strings('hi'), task),
                label: s.remindMe,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _SecondDay extends StatelessWidget {
  const _SecondDay({required this.date, required this.rating, required this.s});
  final DateTime date;
  final String rating;
  final Strings s;

  @override
  Widget build(BuildContext context) => _PreviewCard(
    key: const ValueKey('muhurta-preview-second'),
    onTap: () => unlockMuhurta(context),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _TimeRow(
          label: formatMuhurtaDate('EEE, d MMM', date, s.lang),
          labelStyle: TodayType.title,
          value: _Rating(rating: rating, s: s, color: ratingColor(rating)),
        ),
        const SizedBox(height: Gap.s),
        _TimeRow(
          label: s.muPreviewTime,
          value: Semantics(
            label: s.muPreviewTimeLocked,
            excludeSemantics: true,
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: _HiddenTime()),
                SizedBox(width: Gap.s),
                Icon(Icons.lock_outline_rounded, size: 18, color: Night.muted),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _HiddenTime extends StatelessWidget {
  const _HiddenTime();

  @override
  Widget build(BuildContext context) => ImageFiltered(
    imageFilter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
    // The placeholder contains no time from the server.
    child: const Text('••:•• – ••:••', style: TodayType.bodyStrong),
  );
}

class MuhurtaPremiumInfo extends StatelessWidget {
  const MuhurtaPremiumInfo({super.key, required this.s, this.moreCount = 0});
  final Strings s;
  final int moreCount;

  @override
  Widget build(BuildContext context) => _PreviewCard(
    key: const ValueKey('muhurta-preview-premium'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s.muPreviewPremium, style: TodayType.title),
        for (final label in [
          if (moreCount > 0) s.muPreviewMore(moreCount),
          s.muLockedB,
          s.muLockedC,
        ]) ...[
          const Divider(height: 12, color: Night.line),
          InkWell(
            onTap: () => unlockMuhurta(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  Expanded(child: Text(label, style: TodayType.bodyStrong)),
                  const SizedBox(width: Gap.s),
                  const Icon(
                    Icons.lock_outline_rounded,
                    size: 17,
                    color: Night.muted,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

class _TimeRow extends StatelessWidget {
  const _TimeRow({
    required this.label,
    required this.value,
    this.labelStyle = TodayType.body,
  });
  final String label;
  final Widget value;
  final TextStyle labelStyle;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(label, style: labelStyle)),
      const SizedBox(width: Gap.s),
      Flexible(
        flex: 2,
        child: Align(alignment: Alignment.centerRight, child: value),
      ),
    ],
  );
}

class _Rating extends StatelessWidget {
  const _Rating({required this.rating, required this.s, required this.color});
  final String rating;
  final Strings s;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color.withValues(alpha: .14),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      child: Text(
        muhurtaRatingName(s, rating),
        style: TodayType.caption.copyWith(
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    ),
  );
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({
    super.key,
    required this.child,
    this.onTap,
    this.border = Night.line,
  });
  final Widget child;
  final VoidCallback? onTap;
  final Color border;

  @override
  Widget build(BuildContext context) => Material(
    color: Night.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: border),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: const EdgeInsets.all(14), child: child),
    ),
  );
}
