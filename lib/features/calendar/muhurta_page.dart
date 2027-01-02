import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart' show ApiException;
import '../../core/api/models.dart' show Place;
import '../../core/api/chat.dart';
import '../../core/api/city_clock.dart';
import 'calendar_offer_footer.dart';
import '../../core/api/muhurta.dart';
import '../../core/i18n/strings.dart';
import '../../core/i18n/open_start_strings.dart';
import '../../core/state/billing.dart';
import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../me/city_picker.dart' show CityPicker;
import '../premium/premium_unlock_button.dart';
import '../today/ask_bar.dart';
import '../today/today_style.dart';
import '../today/why_button.dart';
import '../today/window_clock.dart';
import 'hour_list.dart';
import 'muhurta_labels.dart';
import 'muhurta_preview.dart';
import 'panchang_page.dart';
import 'window_remind.dart';

export 'muhurta_labels.dart' show ratingColor;

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
bool _same(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// The best days and times for a task, one chosen day at a time: a date strip with a month view, the task's best
/// windows, and the day hour by hour. For paying accounts.
class MuhurtaPage extends ConsumerStatefulWidget {
  const MuhurtaPage({super.key});
  @override
  ConsumerState<MuhurtaPage> createState() => _MuhurtaPageState();
}

class _MuhurtaPageState extends ConsumerState<MuhurtaPage> {
  String _task = muhurtaTasks.first;
  DateTime _selected = _day(DateTime.now());
  Timer? _tick;
  DateTime? _lastPreviewStart;

  @override
  void initState() {
    super.initState();
    // The NOW row moves while the page is open.
    _tick = Timer.periodic(const Duration(seconds: 20), (_) {
      if (!mounted) return;
      final lastStart = _lastPreviewStart;
      if (lastStart != null && !lastStart.isAfter(ref.read(nowProvider)())) {
        _lastPreviewStart = null;
        ref.invalidate(muhurtaPreviewProvider(_task));
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _select(DateTime d) => setState(() => _selected = _day(d));

  /// Choose where it happens. Returns the place, or null for "my home city"; the back button changes nothing.
  String _directionLabel(Strings s, String? direction) => switch (direction) {
        'east' => s.dirEast,
        'south' => s.dirSouth,
        'west' => s.dirWest,
        'north' => s.dirNorth,
        _ => s.muAnyDirection,
      };

  Future<void> _pickDirection(Strings s, String? current) {
    final notifier = ref.read(muhurtaWhereProvider.notifier);
    final options = <(String?, String, String)>[
      (null, s.muAnyDirection, 'any'),
      ('east', s.dirEast, 'east'),
      ('south', s.dirSouth, 'south'),
      ('west', s.dirWest, 'west'),
      ('north', s.dirNorth, 'north'),
    ];
    return showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Night.surface,
      builder: (context) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Text(
                s.directionOfTravel,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Night.text),
              ),
            ),
            for (final (id, label, keySuffix) in options)
              ListTile(
                key: ValueKey('direction-$keySuffix'),
                title: Text(
                  label,
                  style: TextStyle(
                    fontWeight: current == id ? FontWeight.w600 : FontWeight.w400,
                    color: Night.text,
                  ),
                ),
                trailing: current == id
                    ? const Icon(Icons.check_rounded, color: Night.violet)
                    : null,
                onTap: () {
                  notifier.setDirection(id != null && current == id ? null : id);
                  Navigator.of(context).pop();
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _pickPlace() async {
    final s = ref.read(settingsProvider).s;
    final picked = await Navigator.of(context).push<({Place? place})>(MaterialPageRoute(
      builder: (ctx) => StarryScaffold(
        title: Text(s.muhurtaWhere),
        body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: CityPicker(
              showTitle: false,
              onPicked: (p) => Navigator.of(ctx).pop((place: p)),
              onSkip: ref.read(muhurtaWhereProvider).place == null ? null : () => Navigator.of(ctx).pop((place: null)),
              skipLabel: s.useHomeCity,
            ),
          ),
      ),
    ));
    if (picked != null) {
      ref.read(muhurtaWhereProvider.notifier).setPlace(picked.place);
    }
  }

  Future<void> _openMonth() async {
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      backgroundColor: Night.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _MonthSheet(task: _task, selected: _selected),
    );
    if (mounted && picked != null) _select(picked);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final lang = settings.lang;
    final where = ref.watch(muhurtaWhereProvider);
    final subscription = ref.watch(subscriptionProvider);
    final premium = subscription.value?.premium;
    final checkingPlan = premium == null && subscription.isLoading;
    final detail = premium == false || checkingPlan
        ? null
        : ref.watch(muhurtaDayProvider((_task, _selected)));
    final detailError = detail?.error;
    final free = premium == false ||
        (premium == null && detailError is ApiException && detailError.status == 402);
    final preview = free ? ref.watch(muhurtaPreviewProvider(_task)) : null;
    final visiblePreview = preview?.isLoading == false ? preview?.asData?.value : null;
    final windows = visiblePreview?.first?.windows ?? const <MuhurtaWindow>[];
    final now = ref.watch(nowProvider)();
    final upcoming = windows.where((window) => window.startAt.isAfter(now));
    final featuredWindow = upcoming.firstOrNull;
    // When the last offered slot starts, ask the server for the next favourable date.
    _lastPreviewStart = upcoming.lastOrNull?.startAt;

    Widget chip(String id) {
      final on = _task == id;
      return GestureDetector(
        key: ValueKey('task-$id'),
        onTap: () => setState(() => _task = id),
        child: Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: on ? Night.text : Night.surface, borderRadius: BorderRadius.circular(99)),
          child: Text(muhurtaTaskName(s, id), style: TodayType.body.copyWith(fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: on ? Night.night950 : Night.muted)),
        ),
      );
    }

    final visibleDay = free
        ? (featuredWindow == null ? null : visiblePreview?.first)
        : detail?.value?.task;
    final topicDate = free || checkingPlan ? visibleDay?.date : _selected;
    final ranges = free
        ? [if (featuredWindow != null) featuredWindow.range]
        : [for (final window in visibleDay?.windows ?? const <MuhurtaWindow>[]) window.range];
    final moreDays = (visiblePreview?.moreCount ?? 0) + (visiblePreview?.second == null ? 0 : 1);
    final offer = featuredWindow != null && moreDays > 0
        ? PremiumUnlockButton(key: const ValueKey('muhurta-preview-unlock'), label: s.goodTimingsHint, source: 'muhurta')
        : null;
    final pinOffer = pinCalendarOffer(context);
    final taskName = muhurtaTaskName(s, _task);
    final englishTask = muhurtaTaskName(const Strings('en'), _task).toLowerCase();
    final topic = AskTopic(
      source: 'calendar',
      label: topicDate == null
          ? '${s.muhurta} · $taskName'
          : s.muhurtaTopic(taskName, formatMuhurtaDate('EEE d MMM', topicDate, lang)),
      note: [
        topicDate == null
            ? 'Planning $englishTask.'
            : 'Planning $englishTask on ${formatMuhurtaDate('EEEE d MMMM', topicDate, 'en')}.',
        if (visibleDay != null) 'The day is rated ${visibleDay.rating}.',
        if (ranges.isNotEmpty) '${free ? 'Best time' : 'Best windows'}: ${ranges.join(', ')}.',
      ].join(' '),
      starters: s.askStarters('calendar'),
    );

    return StarryScaffold(
      title: Text(s.muhurtaPageTitle, style: TodayType.title.copyWith(fontWeight: FontWeight.w600)),
      bottomNavigationBar: CalendarOfferFooter(offer: pinOffer ? offer : null, ask: AskPageBar(hint: s.askThisDay, topic: topic)),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
          SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
              for (final id in muhurtaTasks) ...[chip(id), const SizedBox(width: 8)],
            ]),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 18,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              InkWell(
                key: const ValueKey('muhurta-place'),
                onTap: _pickPlace,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          where.place?.label(lang) ?? s.homeCity,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w400,
                            color: where.place == null ? Night.muted : Night.text,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(Icons.keyboard_arrow_down_rounded, size: 17, color: Night.muted),
                    ],
                  ),
                ),
              ),
              if (_task == 'travel')
                InkWell(
                  key: const ValueKey('muhurta-direction'),
                  onTap: () => _pickDirection(s, where.direction),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            _directionLabel(s, where.direction),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w400,
                              color: where.direction == null ? Night.muted : Night.text,
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(Icons.keyboard_arrow_down_rounded, size: 17, color: Night.muted),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (checkingPlan || preview?.isLoading == true)
            const _MuhurtaLoading()
          else if (preview != null)
            if (visiblePreview != null)
              MuhurtaFreePreview(
                day: visibleDay,
                today: cityClock(now, visiblePreview.timezone),
                moreDays: moreDays,
                offer: pinOffer ? null : offer,
                window: featuredWindow,
                task: _task,
                s: s,
              )
            else
              _PreviewFallback(
                s: s,
                error: preview.error,
                onRetry: () => ref.invalidate(muhurtaPreviewProvider(_task)),
              )
          else if (detail != null) ...[
            _DateCard(task: _task, selected: _selected, lang: lang, detail: detail.value, onSelect: _select, onMonth: _openMonth),
            const SizedBox(height: Gap.l),
            detail.when(
              loading: () => const _MuhurtaLoading(),
              error: (e, _) => Column(children: [
                Text(s.loadError, key: const ValueKey('muhurta-error'), textAlign: TextAlign.center),
                TextButton(key: const ValueKey('muhurta-retry'), onPressed: () => ref.invalidate(muhurtaDayProvider((_task, _selected))), child: Text(s.retry)),
              ]),
              data: (d) => _DayBody(detail: d, task: _task, lang: lang, s: s),
            ),
          ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MuhurtaLoading extends StatelessWidget {
  const _MuhurtaLoading();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(48),
    child: Center(child: CircularProgressIndicator(key: ValueKey('muhurta-loading'))),
  );
}

class _PreviewFallback extends StatelessWidget {
  const _PreviewFallback({required this.s, required this.error, required this.onRetry});

  final Strings s;
  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final unavailable = error is ApiException && (error as ApiException).status == 404;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(unavailable ? s.muPreviewEmpty : s.loadError, key: const ValueKey('muhurta-locked')),
        if (!unavailable)
          TextButton(
            key: const ValueKey('muhurta-preview-retry'),
            onPressed: onRetry,
            child: Text(s.retry),
          ),
        const SizedBox(height: Gap.m),
      ],
    );
  }
}

/// The chosen date with arrows, a tap-for-month area and a strip of seven days with a dot for each day's rating.
class _DateCard extends ConsumerWidget {
  const _DateCard({required this.task, required this.selected, required this.lang, required this.detail, required this.onSelect, required this.onMonth});
  final String task;
  final DateTime selected;
  final String lang;
  final MuhurtaDetail? detail;
  final void Function(DateTime) onSelect;
  final VoidCallback onMonth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final days = [for (var i = -3; i <= 3; i++) DateTime(selected.year, selected.month, selected.day + i)];
    final months = {for (final d in days) (d.year, d.month)};
    String? ratingOf(DateTime d) {
      final list = ref.watch(muhurtaMonthProvider((task, d.year, d.month))).value;
      if (list == null) return null;
      for (final x in list) {
        if (_same(x.date, d)) return x.rating;
      }
      return null;
    }

    for (final m in months) {
      ref.watch(muhurtaMonthProvider((task, m.$1, m.$2)));
    }
    final sub = detail == null ? '' : '${detail!.tithi.of(lang)} · ${detail!.paksha == 'shukla' ? s.shukla : s.krishna}';

    Widget arrow(IconData icon, String key, int by) => InkWell(
          key: ValueKey(key),
          borderRadius: BorderRadius.circular(14),
          onTap: () => onSelect(DateTime(selected.year, selected.month, selected.day + by)),
          child: Container(width: 44, height: 56, decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(16)), child: Icon(icon)),
        );

    return Column(children: [
      Row(children: [
        arrow(Icons.chevron_left_rounded, 'mu-prev', -1),
        const SizedBox(width: Gap.s),
        Expanded(
          child: InkWell(
            key: const ValueKey('mu-month'),
            borderRadius: BorderRadius.circular(16),
            onTap: onMonth,
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.symmetric(horizontal: Gap.m, vertical: 6),
              decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                const Icon(Icons.calendar_month_rounded, size: 20, color: Night.teal),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(formatMuhurtaDate('EEE, d MMM y', selected, lang), key: const ValueKey('mu-date'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TodayType.bodyStrong),
                    if (sub.isNotEmpty) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TodayType.caption),
                  ]),
                ),
              ]),
            ),
          ),
        ),
        const SizedBox(width: Gap.s),
        arrow(Icons.chevron_right_rounded, 'mu-next', 1),
      ]),
      const SizedBox(height: Gap.s),
      Row(children: [
        for (final d in days)
          Expanded(
            child: GestureDetector(
              key: ValueKey('mu-strip-${d.month}-${d.day}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelect(d),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                constraints: const BoxConstraints(minHeight: 64),
                padding: const EdgeInsets.symmetric(vertical: 5),
                decoration: BoxDecoration(color: _same(d, selected) ? Night.text : Night.surface, borderRadius: BorderRadius.circular(16)),
                child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(formatMuhurtaDate('E', d, lang), style: TodayType.caption.copyWith(color: _same(d, selected) ? const Color(0xFF4A4580) : Night.muted)),
                  const SizedBox(height: 2),
                  Text('${d.day}', style: TodayType.title.copyWith(fontWeight: _same(d, selected) ? FontWeight.w600 : FontWeight.w400, color: _same(d, selected) ? Night.night950 : Night.text)),
                  const SizedBox(height: 4),
                  Builder(builder: (_) {
                    final r = ratingOf(d);
                    return Container(key: ValueKey('mu-dot-${d.month}-${d.day}'), width: 6, height: 6, decoration: BoxDecoration(shape: BoxShape.circle, color: r == null ? Colors.transparent : ratingColor(r)));
                  }),
                ]),
              ),
            ),
          ),
      ]),
    ]);
  }
}

/// Everything under the date strip for one day.
class _DayBody extends StatelessWidget {
  const _DayBody({required this.detail, required this.task, required this.lang, required this.s});
  final MuhurtaDetail detail;
  final String task;
  final String lang;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    if (detail.sunrise == null) {
      return TodayCard(
        key: const ValueKey('mu-no-sunrise'),
        child: Text(s.muhurtaNoSunrise, style: TodayType.body),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _BestCard(detail: detail, task: task, lang: lang, s: s),
      if (detail.choghadiya.isNotEmpty) ...[
        const SizedBox(height: Gap.l),
        HourList(key: ValueKey(detail.date), detail: detail, task: task, now: DateTime.now(), s: s),
      ],
      if (detail.choghadiya.isNotEmpty || detail.spans.isNotEmpty || detail.muhurtas.isNotEmpty) ...[
        const SizedBox(height: Gap.s),
        TextButton(
          key: const ValueKey('mu-panchang'),
          style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PanchangPage(detail: detail, s: s))),
          child: Text(s.fullPanchang, textAlign: TextAlign.center),
        ),
      ],
    ]);
  }
}

/// The task's verdict for the day and its best windows with the reasons, and a reminder for the next window to come.
class _BestCard extends StatelessWidget {
  const _BestCard({required this.detail, required this.task, required this.lang, required this.s});
  final MuhurtaDetail detail;
  final String task;
  final String lang;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    final t = detail.task;
    final color = ratingColor(t.rating);
    final label = '${muhurtaTaskName(s, task)} · ${formatMuhurtaDate('d MMM y', detail.date, lang)}';
    final now = DateTime.now();
    // The first window that has not started yet can be reminded; ids are the day and the place in the list.
    var nextIndex = -1;
    for (var i = 0; i < t.windows.length; i++) {
      if (t.windows[i].startAt.isAfter(now)) {
        nextIndex = i;
        break;
      }
    }
    return TodayCard(
      key: const ValueKey('mu-best'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('${s.bestForTitle}: ${muhurtaTaskName(s, task)}', style: TodayType.bodyStrong.copyWith(fontWeight: FontWeight.w600))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(color: color.withValues(alpha: .16), borderRadius: BorderRadius.circular(99)),
            child: Text(muhurtaRatingName(s, t.rating), key: const ValueKey('mu-rating'), style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12)),
          ),
          if (t.isAvoid)
            WhyButton(s: s, source: 'calendar', analyticsTopic: 'muhurta', label: '${muhurtaRatingName(s, t.rating)} · $label', reasons: t.avoid.map((r) => r.of(lang))),
        ]),
        const SizedBox(height: Gap.s),
        if (t.isAvoid)
          for (final r in t.avoid) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(r.of(lang), style: TodayType.body))
        else if (t.windows.isEmpty)
          Text(s.muhurtaNoWindow, style: TodayType.body)
        else
          for (final w in t.windows) ...[
            Row(children: [
              Expanded(child: Text(w.range, key: ValueKey('mu-window-${w.start}'), style: TodayType.hero.copyWith(color: color, fontFeatures: const [FontFeature.tabularFigures()]))),
              WhyButton(s: s, source: 'calendar', analyticsTopic: 'muhurta', label: '${w.range} · $label', reasons: w.reasons.map((r) => r.of(lang))),
            ]),
            for (final r in w.reasons) Text(r.of(lang), style: TodayType.caption),
            const SizedBox(height: Gap.s),
          ],
        if (nextIndex >= 0) ...[
          const SizedBox(height: Gap.s),
          WindowRemindButton(
            key: const ValueKey('mu-remind'),
            window: t.windows[nextIndex],
            id: 8000000 + detail.date.month * 10000 + detail.date.day * 100 + nextIndex,
            title: muhurtaTaskName(s, task),
            titleEn: muhurtaTaskName(const Strings('en'), task),
            titleHi: muhurtaTaskName(const Strings('hi'), task),
          ),
        ],
      ]),
    );
  }
}

/// A month calendar with each day's rating for the task; tapping a day picks it.
class _MonthSheet extends ConsumerStatefulWidget {
  const _MonthSheet({required this.task, required this.selected});
  final String task;
  final DateTime selected;
  @override
  ConsumerState<_MonthSheet> createState() => _MonthSheetState();
}

class _MonthSheetState extends ConsumerState<_MonthSheet> {
  late int _year = widget.selected.year;
  late int _month = widget.selected.month;

  void _move(int by) {
    final d = DateTime(_year, _month + by);
    setState(() {
      _year = d.year;
      _month = d.month;
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final lang = settings.lang;
    final data = ref.watch(muhurtaMonthProvider((widget.task, _year, _month)));
    final first = DateTime(_year, _month);
    final lead = first.weekday % 7; // Sunday first
    final count = DateTime(_year, _month + 1, 0).day;
    final today = _day(DateTime.now());
    final ratings = {for (final d in data.value ?? const <MuhurtaDay>[]) d.date.day: d.rating};
    final weekdays = [for (var i = 0; i < 7; i++) formatMuhurtaDate('E', DateTime(2024, 1, 7 + i), lang)];
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            IconButton(key: const ValueKey('mu-month-prev'), onPressed: () => _move(-1), icon: const Icon(Icons.chevron_left_rounded)),
            Expanded(child: Text(formatMuhurtaDate('MMMM y', first, lang), key: const ValueKey('mu-month-title'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
            IconButton(key: const ValueKey('mu-month-next'), onPressed: () => _move(1), icon: const Icon(Icons.chevron_right_rounded)),
          ]),
          Row(children: [for (final w in weekdays) Expanded(child: Text(w.toUpperCase(), textAlign: TextAlign.center, style: const TextStyle(fontSize: 10.5, color: Night.muted, fontWeight: FontWeight.w600)))]),
          const SizedBox(height: 6),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.05,
            mainAxisExtent: MediaQuery.textScalerOf(context).scale(14) > 18
                ? MediaQuery.textScalerOf(context).scale(14) + 25
                : null,
            children: [
              for (var i = 0; i < lead; i++) const SizedBox.shrink(),
              for (var n = 1; n <= count; n++)
                GestureDetector(
                  key: ValueKey('mu-month-day-$n'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(context).pop(DateTime(_year, _month, n)),
                  child: Container(
                    margin: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: _same(DateTime(_year, _month, n), widget.selected) ? Colors.white : null,
                      borderRadius: BorderRadius.circular(12),
                      border: _same(DateTime(_year, _month, n), today) ? Border.all(color: Night.violet, width: 1.4) : null,
                    ),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('$n', style: TextStyle(fontWeight: _same(DateTime(_year, _month, n), widget.selected) ? FontWeight.w600 : FontWeight.w400, color: _same(DateTime(_year, _month, n), widget.selected) ? Night.night950 : null)),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Container(width: 6, height: 6, decoration: BoxDecoration(shape: BoxShape.circle, color: ratings[n] == null ? Colors.transparent : ratingColor(ratings[n]!))),
                    ]),
                  ),
                ),
            ],
          ),
        ]),
      ),
    );
  }
}
