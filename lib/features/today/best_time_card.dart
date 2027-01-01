import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/models.dart';
import '../../core/i18n/strings.dart';
import '../../core/i18n/open_start_strings.dart';
import '../../core/reminders/local_reminders.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../me/city_picker.dart' show homeCityLabel;
import '../premium/paywall_page.dart';
import 'all_times_sheet.dart';
import 'for_you_line.dart';
import 'today_style.dart';
import 'why_button.dart';
import 'window_clock.dart';

/// "Best time today": the next good time as one line, how long until it opens, one reminder button, and the time to go
/// easy underneath. It is the reason to come back later in the day.
class BestTimeCard extends ConsumerStatefulWidget {
  const BestTimeCard({super.key, required this.card, required this.offset, this.includePersonalLine = true});
  final bool includePersonalLine;
  final DayCard card;
  final int offset; // 0 = today, 1 = tomorrow

  @override
  ConsumerState<BestTimeCard> createState() => _BestTimeCardState();
}

class _BestTimeCardState extends ConsumerState<BestTimeCard> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {}); // the countdown moves on
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  String _hhmm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _remind(Strings s, DayWindow w, int id) async {
    final now = ref.read(nowProvider)();
    var at = w.start.subtract(const Duration(minutes: 15));
    if (!at.isAfter(now)) {
      at = w.start; // opens within 15 minutes: remind when it opens
    }
    final pair = windowLabelPair(w.label);
    final ok = await ref.read(reminderBookProvider.notifier).set(
          kind: 'timing_window',
          id: id,
          at: at,
          title: s.windowSoonTitle(w.label),
          titleEn: pair.en,
          titleHi: pair.hi,
          body: w.range,
        );
    if (!ok && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(s.reminderNeedsAllow)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final card = widget.card;
    final title = widget.offset == 0
        ? s.bestTimeToday
        : widget.offset == 1
            ? s.bestTimeTomorrow
            : s.bestTimeThatDay;
    if (card.windowsLocked) {
      final rahu = card.publicRahuKaal;
      return TodayCard(
        key: const ValueKey('best-time-locked'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              const Icon(Icons.lock_outline_rounded, color: Night.gold, size: 16),
              const SizedBox(width: Gap.s),
              Expanded(child: Text(title, style: TodayType.title)),
            ]),
            const SizedBox(height: Gap.s),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Night.violet), foregroundColor: Night.text,
              ),
              onPressed: () => PaywallPage.openLocked(context, 'best_time'),
              child: Text(s.seeBestTimeWithPremium, textAlign: TextAlign.center),
            ),
            if (rahu != null) ...[
              const SizedBox(height: Gap.s),
              Row(children: [
                const Icon(Icons.circle, size: 7, color: Night.rose),
                const SizedBox(width: Gap.s),
                Expanded(child: Text('${s.rahuKaalLabel} ${rahu.range}',
                  key: const ValueKey('rahu-kaal-free'), style: TodayType.caption)),
              ]),
            ],
          ],
        ),
      );
    }

    final clock = ref.watch(nowProvider)();
    final day = clock.add(Duration(days: widget.offset));
    final best = [for (final w in card.best) DayWindow(w, day)];
    final avoidWindow = card.rahuKaal;
    if (best.isEmpty && avoidWindow == null) return const SizedBox.shrink();
    final now =
        widget.offset == 0 ? clock : DateTime(day.year, day.month, day.day);
    final next = nextWindow(best, now);
    final open = next != null && !next.start.isAfter(now);
    final canRemind = next != null && next.start.isAfter(clock);
    final id = next == null ? 0 : reminderIdFor(next, best.indexOf(next));
    final isSet = (ref.watch(reminderBookProvider)[id] ?? 0) >
        clock.millisecondsSinceEpoch;
    final setAt = ref.read(reminderBookProvider)[id];

    final cityLabel = homeCityLabel(ref);

    return TodayCard(
      key: const ValueKey('best-time-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: TodayType.title)),
              InkWell(
                key: const ValueKey('best-time-see-all'),
                onTap: () => showAllTimes(
                  context,
                  card: card,
                  day: day,
                  now: clock,
                  s: s,
                  cityLabel: cityLabel,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text('${s.seeAll} ›', style: TodayType.caption),
                ),
              ),
            ],
          ),
          const SizedBox(height: Gap.m),
          // Only on its own date: a card left open past midnight keeps yesterday's line off today.
          if (widget.includePersonalLine && widget.offset == 0 && card.forYou != null && DateUtils.isSameDay(DateTime.tryParse(card.date), clock)) ...[
            ForYouLine(line: card.forYou!, s: s),
            const SizedBox(height: Gap.m),
          ],
          if (next == null)
            Text(s.noMoreToday, style: TodayType.body)
          else ...[
            Text(
              '${open ? s.windowNow : s.nextWindow} · ${next.label}'
                  .toUpperCase(),
              style: TodayType.label.copyWith(color: Night.gold),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    next.range,
                    key: const ValueKey('best-time-range'),
                    style: TodayType.hero,
                  ),
                ),
                WhyButton.dayWindow(
                  s: s,
                  source: 'today',
                  date: card.date,
                  window: next.window,
                ),
              ],
            ),
            if (next.window.reason != null) ...[
              const SizedBox(height: 4),
              Text(
                next.window.reason!,
                key: const ValueKey('best-time-reason'),
                style: TodayType.body,
              ),
            ],
            if (widget.offset == 0) ...[
              const SizedBox(height: Gap.m),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: waitProgress(next, now),
                  minHeight: 6,
                  backgroundColor: Night.surfaceRaised,
                  valueColor: const AlwaysStoppedAnimation(Night.cyan),
                ),
              ),
              const SizedBox(height: Gap.s),
              Row(
                children: [
                  Text(_hhmm(now), style: TodayType.caption),
                  const SizedBox(width: Gap.s),
                  Expanded(
                    child: Text(
                      open
                          ? s.openNow
                          : s.opensIn(
                              durationLabel(next.start.difference(now), s),
                            ),
                      textAlign: TextAlign.end,
                      style: TodayType.caption.copyWith(color: Night.text),
                    ),
                  ),
                ],
              ),
            ],
            if (canRemind) ...[
              const SizedBox(height: Gap.m),
              LightPillButton(
                key: const ValueKey('best-time-remind'),
                done: isSet,
                label: isSet
                    ? s.reminderSetAt(
                        _hhmm(DateTime.fromMillisecondsSinceEpoch(setAt ?? 0)),
                      )
                    : s.remindBefore,
                onTap: isSet ? null : () => _remind(s, next, id),
              ),
            ],
          ],
          if (avoidWindow != null) ...[
            const SizedBox(height: Gap.m),
            const Divider(height: 1, color: Night.line),
            const SizedBox(height: Gap.m),
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Night.rose,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: Gap.s),
                Expanded(
                  child: Text(
                    '${avoidWindow == card.publicRahuKaal ? s.rahuKaalLabel : avoidWindow.label} ${avoidWindow.range}',
                    style: TodayType.caption,
                  ),
                ),
                WhyButton.dayWindow(
                  s: s,
                  source: 'today',
                  date: card.date,
                  window: avoidWindow,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
