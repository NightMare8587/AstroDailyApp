import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_client.dart';
import '../../core/api/chat.dart';
import '../../core/api/models.dart' show DayCard;
import '../../core/i18n/strings.dart';
import '../../core/i18n/open_start_strings.dart';
import '../../core/state/billing.dart';
import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../premium/premium_unlock_button.dart';
import '../today/ask_bar.dart';
import '../today/today_style.dart';
import '../today/why_button.dart';
import 'window_remind.dart';
import 'calendar_offer_footer.dart';
import 'date_check_preview.dart';
import 'muhurta_page.dart' show ratingColor;

/// The activities, in the order shown. The first few are free; the server decides (a free account gets status 402 for
/// the rest), this list only draws the lock.
const dateCheckTasks = ['travel', 'celebration', 'job', 'marriage', 'business', 'vehicle', 'housewarming', 'property', 'study'];
const _freeTasks = {'travel', 'celebration', 'job'};

String dateCheckTaskName(Strings s, String id) => switch (id) {
      'travel' => s.taskTravel,
      'celebration' => s.taskCelebration,
      'job' => s.taskJob,
      'marriage' => s.taskMarriage,
      'business' => s.taskBusiness,
      'vehicle' => s.taskVehicle,
      'housewarming' => s.taskHousewarming,
      'property' => s.taskProperty,
      _ => s.taskStudy,
    };

String _verdict(Strings s, String rating) => switch (rating) {
      'best' => s.dcBest,
      'good' => s.dcGood,
      'okay' => s.dcOkay,
      _ => s.dcAvoid,
    };

final _dateCheckTodayProvider = FutureProvider.autoDispose<DayCard?>((ref) {
  if (ref.watch(dayOffsetProvider) == 0) return ref.watch(cardProvider.future);
  final settings = ref.watch(settingsProvider);
  return ref.watch(apiClientProvider).myCard(lang: settings.lang, placeId: settings.homePlace?.id);
});

/// "Is this date good for…?": pick what you plan and a date, get a verdict. A free account sees the verdict and its main
/// reason for a few activities; the other activities, the best times, every reason and better days are Premium.
class DateCheckPage extends ConsumerStatefulWidget {
  const DateCheckPage({super.key, this.now});
  final DateTime? now; // tests set the clock

  @override
  ConsumerState<DateCheckPage> createState() => _DateCheckPageState();
}

class _DateCheckPageState extends ConsumerState<DateCheckPage> {
  String _task = dateCheckTasks.first;
  DateTime? _pickedDate;
  late final DateTime _today;

  @override
  void initState() {
    super.initState();
    final n = widget.now ?? DateTime.now();
    _today = DateTime(n.year, n.month, n.day);
  }

  String _fmt(DateTime d, String lang, [String pattern = 'EEEE, d MMMM y']) {
    try {
      return DateFormat(pattern, lang == 'hi' ? 'hi' : 'en').format(d);
    } catch (_) {
      return '${d.day}/${d.month}/${d.year}';
    }
  }

  /// The month sheet: a plain grid of days from today to a year ahead; a tap picks the day and closes it.
  Future<void> _pick(DateTime today, DateTime selected) async {
    final d = await showModalBottomSheet<DateTime>(
      context: context,
      backgroundColor: Night.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => DateSheet(today: today, selected: selected),
    );
    if (mounted && d != null) setState(() => _pickedDate = DateTime(d.year, d.month, d.day));
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final lang = settings.lang;
    final free = ref.watch(isPremiumProvider) == false;
    final todayCard = free && widget.now == null ? ref.watch(_dateCheckTodayProvider).value : null;
    final cityDate = DateTime.tryParse(todayCard?.date ?? '');
    final today = cityDate ?? _today;
    final selected = _pickedDate ?? (todayCard?.timesOver == true
        ? DateTime(today.year, today.month, today.day + 1)
        : today);
    final locked = free && !_freeTasks.contains(_task);
    final result = locked ? null : ref.watch(dateCheckProvider((_task, selected)));
    final check = result?.value;
    final refusal = result?.error;
    final taskLocked = locked || (free && refusal is ApiException && refusal.status == 402);
    final offer = taskLocked || (free && check?.full == false)
        ? PremiumUnlockButton(
            key: ValueKey(taskLocked ? 'dc-task-locked' : 'dc-full-locked'),
            source: taskLocked ? 'date_check_task' : 'date_check_full',
            label: s.offerHeadline('date_check_full').$1,
          )
        : null;
    final pin = pinCalendarOffer(context);

    Widget chip(String id) {
      final lockedHere = free && !_freeTasks.contains(id);
      final on = _task == id;
      return GestureDetector(
        key: ValueKey('dc-task-$id'),
        onTap: () => setState(() => _task = id),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: on ? Night.text : Night.surface, borderRadius: BorderRadius.circular(99)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (lockedHere) ...[const Icon(Icons.lock_outline_rounded, size: 13, color: Night.muted), const SizedBox(width: 4)],
            Text(dateCheckTaskName(s, id), style: TodayType.body.copyWith(fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: on ? Night.night950 : Night.muted)),
          ]),
        ),
      );
    }

    // Five days from the chosen one (never before today): the same tiles as the Today screen.
    final first = selected.subtract(const Duration(days: 2)).isBefore(today) ? today : selected.subtract(const Duration(days: 2));
    final days = [for (var i = 0; i < 5; i++) DateTime(first.year, first.month, first.day + i)];
    Widget dayTile(DateTime d) {
      final on = d == selected;
      return Expanded(
        child: GestureDetector(
          key: ValueKey('dc-day-${d.month}-${d.day}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _pickedDate = d),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            height: 56,
            decoration: BoxDecoration(color: on ? Night.text : Night.surface, borderRadius: BorderRadius.circular(16)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(d == today ? s.today : _fmt(d, lang, 'EEE'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TodayType.caption.copyWith(color: on ? const Color(0xFF4A4580) : Night.muted)),
              const SizedBox(height: 2),
              Text('${d.day}', style: TodayType.title.copyWith(color: on ? Night.night950 : Night.text)),
            ]),
          ),
        ),
      );
    }

    final en = Strings('en');
    final topic = AskTopic(
      source: 'datecheck',
      label: '${dateCheckTaskName(s, _task)}, ${_fmt(selected, lang, 'd MMM y')}',
      note: 'Planning ${dateCheckTaskName(en, _task).toLowerCase()} on ${_fmt(selected, 'en', 'EEEE d MMMM y')}.${check == null ? '' : ' AstroDaily rates it ${check.rating}.${check.reason == null ? '' : ' Main reason: ${check.reason!.en}.'}'}',
      starters: s.askStarters('datecheck'),
    );

    return StarryBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, title: Text(s.dcTitle, style: TodayType.title)),
        bottomNavigationBar: CalendarOfferFooter(offer: pin ? offer : null, ask: AskPageBar(hint: s.askThisDate, topic: topic)),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(Gap.m, 4, Gap.m, Gap.l), children: [
            if (!free) Text(s.dcPlanning.toUpperCase(), style: TodayType.label.copyWith(color: Night.muted)),
            const SizedBox(height: Gap.s),
            SizedBox(
              height: 36,
              child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [for (final id in dateCheckTasks) ...[chip(id), const SizedBox(width: 8)]])),
            ),
            const SizedBox(height: Gap.l),
            if (!free) Text(s.dcWhich.toUpperCase(), style: TodayType.label.copyWith(color: Night.muted)),
            const SizedBox(height: Gap.s),
            Row(children: [
              for (final d in days) dayTile(d),
              if (free)
                Expanded(
                  child: IconButton.filled(
                    key: const ValueKey('dc-date'),
                    tooltip: s.dcPickAnother,
                    onPressed: () => _pick(today, selected),
                    style: IconButton.styleFrom(backgroundColor: Night.surface, foregroundColor: Night.text),
                    icon: const Icon(Icons.calendar_today_outlined),
                  ),
                ),
            ]),
            const SizedBox(height: Gap.s),
            if (!free) Align(
              alignment: Alignment.centerLeft,
              child: GestureDetector(
                key: const ValueKey('dc-date'),
                onTap: () => _pick(today, selected),
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(99)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.event_rounded, size: 16, color: Night.teal),
                    const SizedBox(width: 6),
                    Flexible(child: Text(s.dcPickAnother, maxLines: 1, overflow: TextOverflow.ellipsis, style: TodayType.body.copyWith(color: Night.text))),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: Gap.m),
            if (!free) Text(_fmt(selected, lang), key: const ValueKey('dc-date-line'), style: TodayType.caption),
            const SizedBox(height: Gap.s),
            if (!taskLocked)
              _Result(task: _task, date: selected, fmt: _fmt, onPickDate: (d) => setState(() => _pickedDate = d)),
            if (!pin && offer != null) ...[const SizedBox(height: Gap.s), offer],
          ]),
        ),
      ),
    );
  }
}

/// A bottom sheet with one month at a time: arrows to change month, today ringed, days before today dimmed.
class DateSheet extends ConsumerStatefulWidget {
  const DateSheet({super.key, required this.today, required this.selected});
  final DateTime today;
  final DateTime selected;
  @override
  ConsumerState<DateSheet> createState() => _DateSheetState();
}

class _DateSheetState extends ConsumerState<DateSheet> {
  late DateTime _month = DateTime(widget.selected.year, widget.selected.month);

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final lang = settings.lang;
    String fmt(DateTime d, String p) {
      try {
        return DateFormat(p, lang == 'hi' ? 'hi' : 'en').format(d);
      } catch (_) {
        return '${d.year}-${d.month}';
      }
    }

    final last = widget.today.add(const Duration(days: 365));
    final first = DateTime(widget.today.year, widget.today.month);
    final canPrev = _month.isAfter(first);
    final canNext = DateTime(_month.year, _month.month + 1).isBefore(last);
    final lead = _month.weekday % 7; // Sunday first
    final count = DateTime(_month.year, _month.month + 1, 0).day;
    Widget cell(int n) {
      final d = DateTime(_month.year, _month.month, n);
      final enabled = !d.isBefore(widget.today) && !d.isAfter(last);
      final sel = d == widget.selected;
      final isToday = d == widget.today;
      return GestureDetector(
        key: ValueKey('dc-sheet-day-$n'),
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? () => Navigator.of(context).pop(d) : null,
        child: Container(
          margin: const EdgeInsets.all(2),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: sel ? Night.text : (isToday ? Night.surfaceRaised : null), borderRadius: BorderRadius.circular(12)),
          child: Text('$n', style: TodayType.body.copyWith(fontWeight: sel || isToday ? FontWeight.w800 : FontWeight.w500, color: sel ? Night.night950 : (enabled ? Night.text : Night.muted.withValues(alpha: .4)))),
        ),
      );
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.m, Gap.s, Gap.m, Gap.m),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, decoration: BoxDecoration(color: Night.muted.withValues(alpha: .5), borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: Gap.s),
          Row(children: [
            IconButton(key: const ValueKey('dc-sheet-prev'), onPressed: canPrev ? () => setState(() => _month = DateTime(_month.year, _month.month - 1)) : null, icon: const Icon(Icons.chevron_left_rounded)),
            Expanded(child: Text(fmt(_month, 'MMMM y'), key: const ValueKey('dc-sheet-month'), textAlign: TextAlign.center, style: TodayType.title)),
            IconButton(key: const ValueKey('dc-sheet-next'), onPressed: canNext ? () => setState(() => _month = DateTime(_month.year, _month.month + 1)) : null, icon: const Icon(Icons.chevron_right_rounded)),
          ]),
          Row(children: [for (var i = 0; i < 7; i++) Expanded(child: Text(fmt(DateTime(2024, 1, 7 + i), 'EEEEE'), textAlign: TextAlign.center, style: TodayType.label.copyWith(color: Night.muted)))]),
          const SizedBox(height: Gap.s),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.15,
            children: [for (var i = 0; i < lead; i++) const SizedBox.shrink(), for (var n = 1; n <= count; n++) cell(n)],
          ),
        ]),
      ),
    );
  }
}

class _Result extends ConsumerWidget {
  const _Result({required this.task, required this.date, required this.fmt, required this.onPickDate});
  final String task;
  final DateTime date;
  final String Function(DateTime, String, [String]) fmt;
  final void Function(DateTime) onPickDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final lang = settings.lang;
    final res = ref.watch(dateCheckProvider((task, date)));
    final premium = ref.watch(isPremiumProvider) == true;
    return res.when(
      loading: () => const Padding(padding: EdgeInsets.only(top: 30), child: Center(child: CircularProgressIndicator(key: ValueKey('dc-loading')))),
      error: (e, _) => Column(children: [
              Text(s.loadError, key: const ValueKey('dc-error'), style: const TextStyle(color: Night.muted)),
              TextButton(onPressed: () => ref.invalidate(dateCheckProvider((task, date))), child: Text(s.retry)),
            ]),
      data: (c) {
        if (!c.full && !premium) {
          return Padding(
            padding: const EdgeInsets.only(top: Gap.m),
            child: DateCheckPreview(
              key: const ValueKey('dc-verdict'), check: c, s: s, verdict: _verdict(s, c.rating),
            ),
          );
        }
        final color = ratingColor(c.rating);
        final name = switch (c.rating) { 'best' => s.rateBest, 'good' => s.rateGood, 'okay' => s.rateOkay, _ => s.rateAvoid };
        final label = '${dateCheckTaskName(s, task)} · ${fmt(date, lang, 'd MMM y')}';
        final now = DateTime.now();
        final upcoming = [for (var i = 0; i < c.windows.length; i++) if (c.windows[i].startAt.isAfter(now)) i];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TodayCard(
            key: const ValueKey('dc-verdict'),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(width: 14, height: 14, decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
                const SizedBox(width: 10),
                Expanded(child: Text(name, key: const ValueKey('dc-rating'), style: TodayType.hero.copyWith(color: color))),
                WhyButton(
                  key: const ValueKey('dc-verdict-why'),
                  s: s,
                  source: 'datecheck',
                  analyticsTopic: 'date_check',
                  label: '$name · $label',
                  reasons: [
                    if (c.reason case final reason?) reason.of(lang),
                    if (c.full) for (final reason in c.reasons) reason.of(lang),
                  ],
                ),
              ]),
              const SizedBox(height: Gap.s),
              Text(_verdict(s, c.rating), style: TodayType.body.copyWith(color: Night.text)),
              if (c.reason != null) ...[
                const SizedBox(height: 4),
                Text(c.reason!.of(lang), key: const ValueKey('dc-reason'), style: TodayType.body),
              ],
            ]),
          ),
          const SizedBox(height: Gap.m),
          ...[
            if (c.windows.isNotEmpty) ...[
              _Heading(s.dcTimes),
              TodayCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final w in c.windows)
                    Row(children: [
                      Expanded(child: Text(w.range, key: const ValueKey('dc-window'), style: TodayType.hero.copyWith(color: Night.teal, fontFeatures: const [FontFeature.tabularFigures()]))),
                      WhyButton(s: s, source: 'datecheck', analyticsTopic: 'date_check', label: '${w.range} · $label', reasons: w.reasons.map((r) => r.of(lang))),
                    ]),
                  if (upcoming.isNotEmpty) ...[
                    const SizedBox(height: Gap.s),
                    WindowRemindButton(
                      key: const ValueKey('dc-remind'),
                      window: c.windows[upcoming.first],
                      id: 8500000 + date.month * 10000 + date.day * 100 + upcoming.first,
                      title: dateCheckTaskName(s, task),
                      titleEn: dateCheckTaskName(const Strings('en'), task),
                      titleHi: dateCheckTaskName(const Strings('hi'), task),
                    ),
                  ],
                ]),
              ),
              const SizedBox(height: Gap.m),
            ],
            if (c.reasons.isNotEmpty) ...[
              _Heading(s.dcWhy),
              for (final r in c.reasons) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('•  ${r.of(lang)}', style: TodayType.body.copyWith(color: Night.text))),
              if (c.taraApplied) Padding(padding: const EdgeInsets.only(top: 4), child: Text(s.dcTara, style: TodayType.caption)),
              const SizedBox(height: Gap.m),
            ],
            if (c.better.isNotEmpty) ...[
              _Heading(s.dcBetter),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final b in c.better)
                  GestureDetector(
                    key: ValueKey('dc-better-${b.date.month}-${b.date.day}'),
                    onTap: () => onPickDate(b.date),
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(99)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: ratingColor(b.rating))),
                        const SizedBox(width: 8),
                        Text(fmt(b.date, lang, 'EEE d MMM'), style: TodayType.body.copyWith(color: Night.text)),
                      ]),
                    ),
                  ),
              ]),
              const SizedBox(height: Gap.m),
            ],
          ],
          Text(s.dcNote, style: TodayType.caption),
        ]);
      },
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text.toUpperCase(), style: TodayType.label.copyWith(color: Night.muted)),
      );
}
