import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics.dart';
import '../../core/api/chat.dart';
import '../../core/api/muhurta.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/auth.dart';
import '../../core/state/billing.dart';
import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../ask/open_dhruv.dart';
import '../today/today_style.dart';
import 'muhurta_labels.dart';
import 'slot_verdict.dart';
import 'window_remind.dart';

String verdictName(Strings s, SlotVerdict v) => switch (v) {
      SlotVerdict.veryGood => s.slotVeryGood,
      SlotVerdict.good => s.slotGood,
      SlotVerdict.smallThings => s.slotSmallThings,
      SlotVerdict.goEasy => s.slotGoEasy,
      SlotVerdict.noNewStarts => s.slotNoNewStarts,
    };

Color _color(SlotVerdict v) => v.isBad
    ? Night.rose
    : v == SlotVerdict.smallThings
        ? Night.gold
        : Night.teal;

/// Tick, dash or exclamation, so the answer never rests on colour alone.
class _VerdictIcon extends StatelessWidget {
  const _VerdictIcon(this.verdict);
  final SlotVerdict verdict;

  @override
  Widget build(BuildContext context) {
    final color = _color(verdict);
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: .18)),
      child: Icon(
        verdict.isBad
            ? Icons.priority_high_rounded
            : verdict == SlotVerdict.smallThings
                ? Icons.remove_rounded
                : Icons.check_rounded,
        size: 18,
        color: color,
      ),
    );
  }
}

/// "Your day, hour by hour": one row and one answer for each choghadiya slot of the day, the night ones on request.
class HourList extends ConsumerStatefulWidget {
  const HourList({super.key, required this.detail, required this.task, required this.now, required this.s});
  final MuhurtaDetail detail;
  final String task;
  final DateTime now;
  final Strings s;

  @override
  ConsumerState<HourList> createState() => _HourListState();
}

class _HourListState extends ConsumerState<HourList> {
  bool? _tonight; // null until the person chooses: then open if it is night now

  Future<void> _open(MuhurtaDetail detail, ChoghadiyaSlot slot) async {
    final s = widget.s;
    ref.read(analyticsProvider).event(AnalyticsEvent.whyTap, {
      'topic': 'muhurta',
      'premium': ref.read(isPremiumProvider) == true ? 1 : 0,
    });
    final topic = await showModalBottomSheet<AskTopic>(
      context: context,
      backgroundColor: Night.dusk,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _SlotSheet(detail: detail, slot: slot, s: s),
    );
    if (topic != null && mounted) openDhruvTopic(context, topic);
  }

  @override
  Widget build(BuildContext context) {
    final detail = widget.detail, s = widget.s, now = widget.now;
    final current = detail.slotAt(now);
    final open = _tonight ?? current?.night ?? false;
    final night = detail.choghadiya.where((x) => x.night).toList();

    // Between midnight and sunrise the running slot is in yesterday's night.
    MuhurtaDetail? lastNight;
    ChoghadiyaSlot? stillRunning;
    if (detail.date == DateTime(now.year, now.month, now.day) && detail.choghadiya.isNotEmpty && now.isBefore(detail.choghadiya.first.startAt)) {
      lastNight = ref.watch(muhurtaDayProvider((widget.task, DateTime(now.year, now.month, now.day - 1)))).value;
      stillRunning = lastNight?.slotAt(now);
    }

    Widget row(ChoghadiyaSlot slot, {MuhurtaDetail? from, Key? key}) {
      final of = from ?? detail;
      final verdict = slotVerdict(slot, of.spans);
      final color = _color(verdict);
      final isNow = from != null || identical(slot, current);
      final past = !slot.endAt.isAfter(now);
      final name = verdictName(s, verdict);
      return Padding(
        key: key ?? ValueKey('mu-slot-${slot.night ? 'n' : 'd'}-${slot.start}'),
        padding: const EdgeInsets.only(bottom: 7),
        child: Semantics(
          container: true,
          button: true,
          label: [if (isNow) s.slotNow, name, slot.range].join(', '),
          onTap: () => _open(of, slot),
          excludeSemantics: true,
          child: Material(
              color: isNow ? Night.surfaceRaised : Night.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: isNow ? color : Colors.transparent, width: 1.5),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _open(of, slot),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  child: Row(children: [
                    // A past row is quieter, but its words keep their contrast: only the icon fades.
                    Opacity(opacity: past ? .45 : 1, child: _VerdictIcon(verdict)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Wrap(spacing: 8, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                          Text(name, style: TodayType.bodyStrong.copyWith(fontWeight: FontWeight.w600, color: past ? Night.muted : Night.text)),
                          if (isNow)
                            Container(
                              key: const ValueKey('mu-now'),
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(99)),
                              child: Text(s.slotNow, style: TodayType.label.copyWith(fontWeight: FontWeight.w600, color: Night.night950)),
                            ),
                        ]),
                        Text(slot.range, style: TodayType.caption.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                      ]),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: Night.muted),
                  ]),
                ),
              ),
            ),
          ),
      );
    }

    return Column(
      key: const ValueKey('mu-hours'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s.hourByHour, style: TodayType.title.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        if (stillRunning != null) row(stillRunning, from: lastNight, key: const ValueKey('mu-last-night')),
        for (final x in detail.choghadiya)
          if (!x.night) row(x),
        if (night.isNotEmpty) ...[
          if (open) ...[
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 8),
              child: Text(s.slotsNight.toUpperCase(), style: TodayType.label.copyWith(fontWeight: FontWeight.w600, color: Night.muted)),
            ),
            for (final x in night) row(x),
          ],
          TextButton(
            key: const ValueKey('mu-tonight'),
            style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: () => setState(() => _tonight = !open),
            child: Text(open ? s.showLess : s.showTonight),
          ),
        ],
      ],
    );
  }
}

/// One slot in plain words, the traditional name last. Pops with the topic when the person asks Dhruv.
class _SlotSheet extends ConsumerWidget {
  const _SlotSheet({required this.detail, required this.slot, required this.s});
  final MuhurtaDetail detail;
  final ChoghadiyaSlot slot;
  final Strings s;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final verdict = slotVerdict(slot, detail.spans);
    final name = verdictName(s, verdict);
    final (goodFor, avoid) = s.slotAdvice(
      verdict == SlotVerdict.noNewStarts
          ? 'NoNew'
          : verdict == SlotVerdict.goEasy
              ? 'Easy'
              : const {'Amrit', 'Shubh', 'Labh', 'Char'}.contains(slot.name.en)
                  ? slot.name.en
                  : verdict == SlotVerdict.smallThings
                      ? 'Fair'
                      : 'Good',
    );
    final traditional = s.slotTraditional(
      [for (final x in cautionsIn(slot, detail.spans)) x.name.of(s.lang)],
      slot.name.of(s.lang),
    );
    final signedIn = ref.watch(authProvider.select((auth) => auth.signedIn));
    final index = detail.choghadiya.indexOf(slot);
    // A night slot after midnight is on the next date.
    final on = slot.night && slot.start.compareTo('12:00') < 0
        ? DateTime(detail.date.year, detail.date.month, detail.date.day + 1)
        : detail.date;
    final canRemind = !verdict.isBad && slot.startAt.isAfter(DateTime.now());

    Widget part(String title, String text) => Padding(
          padding: const EdgeInsets.only(top: Gap.m),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TodayType.caption),
            Text(text, style: TodayType.body.copyWith(color: Night.text)),
          ]),
        );

    return SafeArea(
      child: SingleChildScrollView(
        key: const ValueKey('mu-sheet'),
        padding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, Gap.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _VerdictIcon(verdict),
            const SizedBox(height: Gap.s),
            Text(name, style: TodayType.title.copyWith(fontWeight: FontWeight.w600)),
            Text(slot.range, style: TodayType.caption),
            part(s.slotGoodFor, goodFor),
            if (avoid != null) part(s.slotAvoid, avoid),
            part(s.slotTraditionalTitle, traditional),
            if (canRemind) ...[
              const SizedBox(height: Gap.m),
              WindowRemindButton(
                key: const ValueKey('mu-slot-remind'),
                window: MuhurtaWindow(start: slot.start, end: slot.end, startAt: slot.startAt, endAt: slot.endAt, reasons: const []),
                // Past the best-time card's ids (0 to 4 in the last two digits).
                id: 8000000 + detail.date.month * 10000 + detail.date.day * 100 + 50 + index,
                title: _remindTitle(s, verdict),
                titleEn: _remindTitle(const Strings('en'), verdict),
                titleHi: _remindTitle(const Strings('hi'), verdict),
                onRefused: () => Navigator.pop(context), // so the message is not hidden under the sheet
              ),
            ],
            if (signedIn) ...[
              SizedBox(height: canRemind ? Gap.s : Gap.m),
              FilledButton(
                key: const ValueKey('mu-slot-ask'),
                style: FilledButton.styleFrom(
                  backgroundColor: Night.surfaceRaised,
                  foregroundColor: Night.text,
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: () {
                  final label = '$name · ${slot.range} · ${formatMuhurtaDate('d MMM y', on, s.lang)}';
                  final note = [label, traditional, goodFor, ?avoid].join('\n');
                  Navigator.pop(
                    context,
                    AskTopic(
                      source: 'calendar',
                      label: String.fromCharCodes(label.runes.take(80)),
                      note: String.fromCharCodes(note.runes.take(600)),
                      starters: s.askStarters('calendar'),
                    ),
                  );
                },
                child: Text(s.askAboutThisTime, textAlign: TextAlign.center),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String _remindTitle(Strings s, SlotVerdict v) => v == SlotVerdict.smallThings ? s.smallThingsTime : verdictName(s, v);
