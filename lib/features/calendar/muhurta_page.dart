import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_client.dart' show ApiException;
import '../../core/api/models.dart' show Place;
import '../../core/api/chat.dart';
import '../../core/api/muhurta.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../me/city_picker.dart' show CityPicker;
import '../premium/lock_card.dart';
import '../today/ask_bar.dart';
import '../today/today_style.dart';
import '../today/why_button.dart';
import 'window_remind.dart';

const _tasks = ['travel', 'business', 'vehicle', 'housewarming', 'property'];

String _taskName(Strings s, String id) => switch (id) {
      'travel' => s.taskTravel,
      'business' => s.taskBusiness,
      'vehicle' => s.taskVehicle,
      'housewarming' => s.taskHousewarming,
      _ => s.taskProperty,
    };

Color ratingColor(String rating) => switch (rating) {
      'best' => Night.teal,
      'good' => Night.cyan,
      'okay' => Night.gold,
      _ => Night.rose,
    };

String _ratingName(Strings s, String rating) => switch (rating) {
      'best' => s.rateBest,
      'good' => s.rateGood,
      'okay' => s.rateOkay,
      _ => s.rateAvoid,
    };

Color natureColor(String nature) => switch (nature) {
      'good' => Night.teal,
      'neutral' => Night.gold,
      _ => Night.rose,
    };

String natureName(Strings s, String nature) => switch (nature) {
      'good' => s.natureGood,
      'neutral' => s.natureNeutral,
      _ => s.natureBad,
    };

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
bool _same(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

String _fmt(String pattern, DateTime d, String lang) {
  try {
    return DateFormat(pattern, lang == 'hi' ? 'hi' : 'en').format(d);
  } catch (_) {
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}'; // locale data missing
  }
}

/// The best days and times for a task, one chosen day at a time: a date strip with a month view, the choghadiya that
/// is running now, the task's best windows, and the day's choghadiya and special times. For paying accounts.
class MuhurtaPage extends ConsumerStatefulWidget {
  const MuhurtaPage({super.key});
  @override
  ConsumerState<MuhurtaPage> createState() => _MuhurtaPageState();
}

class _MuhurtaPageState extends ConsumerState<MuhurtaPage> {
  String _task = _tasks.first;
  DateTime _selected = _day(DateTime.now());
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // The countdown on the "now" card moves while the page is open.
    _tick = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _select(DateTime d) => setState(() => _selected = _day(d));

  /// Choose where it happens. Returns the place, or null for "my home city"; the back button changes nothing.
  Future<void> _pickPlace() async {
    final s = ref.read(settingsProvider).s;
    final picked = await Navigator.of(context).push<({Place? place})>(MaterialPageRoute(
      builder: (ctx) => Scaffold(
        backgroundColor: Night.night950,
        appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, title: Text(s.muhurtaWhere)),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: CityPicker(
              showTitle: false,
              onPicked: (p) => Navigator.of(ctx).pop((place: p)),
              onSkip: ref.read(muhurtaWhereProvider).place == null ? null : () => Navigator.of(ctx).pop((place: null)),
              skipLabel: s.useHomeCity,
            ),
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
    if (picked != null) _select(picked);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final lang = settings.lang;
    final where = ref.watch(muhurtaWhereProvider);
    final detail = ref.watch(muhurtaDayProvider((_task, _selected)));
    final locked = detail.hasError && detail.error is ApiException && (detail.error as ApiException).status == 402;

    Widget chip(String id) {
      final on = _task == id;
      return GestureDetector(
        key: ValueKey('task-$id'),
        onTap: () => setState(() => _task = id),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: on ? Night.text : Night.surface, borderRadius: BorderRadius.circular(99)),
          child: Text(_taskName(s, id), style: TodayType.body.copyWith(fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: on ? Night.night950 : Night.muted)),
        ),
      );
    }

    Widget pill({Key? key, required Widget child, required bool on, required VoidCallback onTap}) => GestureDetector(
          key: key,
          onTap: onTap,
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: on ? Night.violet.withValues(alpha: .3) : Night.surface, borderRadius: BorderRadius.circular(99)),
            child: child,
          ),
        );

    final topic = AskTopic(
      source: 'calendar',
      label: s.muhurtaTopic(_taskName(s, _task), _fmt('EEE d MMM', _selected, lang)),
      note: () {
        final d = detail.value;
        if (d == null) {
          return 'Planning ${_taskName(Strings('en'), _task).toLowerCase()} on ${_fmt('EEEE d MMMM', _selected, 'en')}.';
        }
        final w = d.task.windows.map((x) => x.range).join(', ');
        return 'Planning ${_taskName(Strings('en'), _task).toLowerCase()} on ${_fmt('EEEE d MMMM', _selected, 'en')}. The day is rated ${d.task.rating}.${w.isEmpty ? '' : ' Best windows: $w.'}';
      }(),
      starters: s.askStarters('calendar'),
    );

    return Scaffold(
      backgroundColor: Night.night950,
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, title: Text(s.muhurta, style: TodayType.title)),
      bottomNavigationBar: AskPageBar(hint: s.askThisDay, topic: topic),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          SizedBox(
            height: 36,
            child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
              for (final id in _tasks) ...[chip(id), const SizedBox(width: 8)],
            ])),
          ),
          const SizedBox(height: Gap.s),
          SizedBox(
            height: 36,
            child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
              pill(
                key: const ValueKey('muhurta-place'),
                on: false,
                onTap: _pickPlace,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.place_outlined, size: 16, color: Night.cyan),
                  const SizedBox(width: 6),
                  ConstrainedBox(constraints: const BoxConstraints(maxWidth: 160), child: Text(where.place?.label(lang) ?? s.homeCity, maxLines: 1, overflow: TextOverflow.ellipsis, style: TodayType.body.copyWith(color: Night.text))),
                  const Icon(Icons.expand_more_rounded, size: 18, color: Night.muted),
                ]),
              ),
              if (_task == 'travel') ...[
                const SizedBox(width: Gap.m),
                Center(child: Text(s.directionOfTravel, style: TodayType.caption)),
                const SizedBox(width: 8),
                for (final (id, label) in [('east', s.dirEast), ('south', s.dirSouth), ('west', s.dirWest), ('north', s.dirNorth)]) ...[
                  pill(
                    key: ValueKey('direction-$id'),
                    on: where.direction == id,
                    // Choosing the one that is already chosen clears it: a direction is optional.
                    onTap: () => ref.read(muhurtaWhereProvider.notifier).setDirection(where.direction == id ? null : id),
                    child: Text(label, style: TodayType.body.copyWith(color: where.direction == id ? Night.text : Night.muted)),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ])),
          ),
          const SizedBox(height: 14),
          if (locked)
            Column(children: [
              LockCard(key: const ValueKey('muhurta-locked'), feature: 'muhurta', title: s.muhurtaLocked, line: s.seePremium),
              const SizedBox(height: Gap.m),
              TodayCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final (icon, text) in [(Icons.schedule_rounded, s.muLockedA), (Icons.wb_twilight_rounded, s.muLockedB), (Icons.block_rounded, s.muLockedC)])
                    Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [Icon(icon, size: 20, color: Night.violet), const SizedBox(width: Gap.m), Expanded(child: Text(text, style: TodayType.body.copyWith(color: Night.text)))])),
                ]),
              ),
            ])
          else ...[
            _DateCard(task: _task, selected: _selected, lang: lang, detail: detail.value, onSelect: _select, onMonth: _openMonth),
            const SizedBox(height: Gap.l),
            detail.when(
              loading: () => const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => Column(children: [
                Text(s.loadError, key: const ValueKey('muhurta-error')),
                TextButton(key: const ValueKey('muhurta-retry'), onPressed: () => ref.invalidate(muhurtaDayProvider((_task, _selected))), child: Text(s.retry)),
              ]),
              data: (d) => _DayBody(detail: d, task: _task, lang: lang, s: s),
            ),
          ],
          const SizedBox(height: 14),
          Text(s.muhurtaNote, style: TodayType.caption),
        ]),
      ),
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
                    Text(_fmt('EEE, d MMM y', selected, lang), key: const ValueKey('mu-date'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TodayType.bodyStrong),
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
                height: 64,
                decoration: BoxDecoration(color: _same(d, selected) ? Night.text : Night.surface, borderRadius: BorderRadius.circular(16)),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(_fmt('E', d, lang), style: TodayType.caption.copyWith(color: _same(d, selected) ? const Color(0xFF4A4580) : Night.muted)),
                  const SizedBox(height: 2),
                  Text('${d.day}', style: TodayType.title.copyWith(color: _same(d, selected) ? Night.night950 : Night.text)),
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
    final now = DateTime.now();
    final current = detail.slotAt(now);
    final next = current == null ? null : detail.slotAfter(current);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _BestCard(detail: detail, task: task, lang: lang, s: s),
      const SizedBox(height: Gap.m),
      if (current != null) ...[
        _NowCard(slot: current, next: next, date: detail.date, now: now, lang: lang, s: s),
        const SizedBox(height: Gap.m),
      ],
      _Timeline(detail: detail, current: current, lang: lang, s: s),
      const SizedBox(height: 14),
      _SpecialTimes(detail: detail, lang: lang, s: s),
      const SizedBox(height: 14),
      _FifteenMuhurtas(detail: detail, now: now, lang: lang, s: s),
    ]);
  }
}

WhyButton _slotWhy(ChoghadiyaSlot slot, DateTime date, Strings s) => WhyButton(
      s: s,
      source: 'calendar',
      analyticsTopic: 'muhurta',
      label: '${slot.name.of(s.lang)} · ${slot.range} · ${_fmt('d MMM y', date, s.lang)}',
      reasons: [slot.meaning.of(s.lang)],
    );

/// The choghadiya running now: a ring that empties as it passes, its name, how long it has left, and what comes next.
class _NowCard extends StatelessWidget {
  const _NowCard({required this.slot, required this.next, required this.date, required this.now, required this.lang, required this.s});
  final ChoghadiyaSlot slot;
  final ChoghadiyaSlot? next;
  final DateTime date;
  final DateTime now;
  final String lang;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    final color = natureColor(slot.nature);
    final total = slot.endAt.difference(slot.startAt).inSeconds;
    final left = slot.endAt.difference(now);
    final fraction = total <= 0 ? 0.0 : (left.inSeconds / total).clamp(0.0, 1.0);
    final hours = left.inHours.toString().padLeft(2, '0');
    final minutes = (left.inMinutes % 60).toString().padLeft(2, '0');
    return Container(
      key: const ValueKey('mu-now'),
      padding: const EdgeInsets.all(Gap.m),
      decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
          const SizedBox(width: 8),
          Expanded(child: Text(s.choghadiyaNow.toUpperCase(), style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.1))),
          _slotWhy(slot, date, s),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          SizedBox(
            width: 96,
            height: 96,
            child: CustomPaint(
              painter: _RingPainter(fraction, color),
              child: Center(
                child: Builder(builder: (context) {
                  final name = slot.name.of(lang);
                  final other = lang == 'hi' ? slot.name.en : (slot.name.hi.isEmpty ? '' : slot.name.hi);
                  return Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(name, key: const ValueKey('mu-now-name'), style: TodayType.title),
                    if (other.isNotEmpty && other != name) Text(other, style: const TextStyle(color: Night.muted, fontSize: 12)),
                  ]);
                }),
              ),
            ),
          ),
          const SizedBox(width: Gap.m),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                decoration: BoxDecoration(color: color.withValues(alpha: .18), borderRadius: BorderRadius.circular(99)),
                child: Text(natureName(s, slot.nature), style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12.5)),
              ),
              const SizedBox(height: 10),
              Text(slot.range, key: const ValueKey('mu-now-range'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()])),
              const SizedBox(height: 8),
              Text(s.endsIn, style: const TextStyle(color: Night.muted, fontSize: 12.5)),
              Text('$hours:$minutes', key: const ValueKey('mu-now-left'), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()])),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        Text(slot.meaning.of(lang), style: const TextStyle(fontSize: 14, height: 1.45, color: Night.muted)),
        if (next case final upcoming?) ...[
          const SizedBox(height: 14),
          Container(
            key: const ValueKey('mu-next-slot'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Night.surfaceRaised, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Text(s.nextLabel.toUpperCase(), style: const TextStyle(color: Night.muted, fontSize: 11.5, letterSpacing: 1)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${upcoming.name.of(lang)} · ${upcoming.range}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  Text(natureName(s, upcoming.nature), style: TextStyle(color: natureColor(upcoming.nature), fontSize: 12.5)),
                ]),
              ),
              _slotWhy(upcoming, date, s),
            ]),
          ),
        ],
      ]),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.fraction, this.color);
  final double fraction;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(6);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..color = Colors.white.withValues(alpha: .1);
    canvas.drawArc(rect, 0, math.pi * 2, false, track);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * fraction, false, arc);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.fraction != fraction || old.color != color;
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
    final label = '${_taskName(s, task)} · ${_fmt('d MMM y', detail.date, lang)}';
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
          Expanded(child: Text('${s.bestForTitle}: ${_taskName(s, task)}', style: TodayType.bodyStrong)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(color: color.withValues(alpha: .16), borderRadius: BorderRadius.circular(99)),
            child: Text(_ratingName(s, t.rating), key: const ValueKey('mu-rating'), style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
          ),
          if (t.isAvoid)
            WhyButton(s: s, source: 'calendar', analyticsTopic: 'muhurta', label: '${_ratingName(s, t.rating)} · $label', reasons: t.avoid.map((r) => r.of(lang))),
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
            for (final r in w.reasons) Text('· ${r.of(lang)}', style: TodayType.caption),
            const SizedBox(height: Gap.s),
          ],
        if (nextIndex >= 0) ...[
          const SizedBox(height: Gap.s),
          WindowRemindButton(
            key: const ValueKey('mu-remind'),
            window: t.windows[nextIndex],
            id: 8000000 + detail.date.month * 10000 + detail.date.day * 100 + nextIndex,
            title: _taskName(s, task),
            titleEn: _taskName(const Strings('en'), task),
            titleHi: _taskName(const Strings('hi'), task),
          ),
        ],
      ]),
    );
  }
}

/// The day as one coloured bar (each choghadiya by how good it is) with sunrise and sunset; "See all" opens every slot of
/// the day and the night, the current one outlined and the ones that overlap the task's best windows starred.
class _Timeline extends StatefulWidget {
  const _Timeline({required this.detail, required this.current, required this.lang, required this.s});
  final MuhurtaDetail detail;
  final ChoghadiyaSlot? current;
  final String lang;
  final Strings s;

  @override
  State<_Timeline> createState() => _TimelineState();
}

class _TimelineState extends State<_Timeline> {
  bool _open = false;

  bool _starred(ChoghadiyaSlot slot) => widget.detail.task.windows.any((w) => w.startAt.isBefore(slot.endAt) && w.endAt.isAfter(slot.startAt));

  @override
  Widget build(BuildContext context) {
    final detail = widget.detail, current = widget.current, lang = widget.lang, s = widget.s;
    Widget row(ChoghadiyaSlot slot) {
      final color = natureColor(slot.nature);
      final isNow = identical(slot, current);
      return Container(
        key: ValueKey('mu-slot-${slot.night ? 'n' : 'd'}-${slot.start}'),
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: isNow ? .16 : .07),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: isNow ? color : Colors.transparent, width: 1.4),
        ),
        child: Row(children: [
          Container(width: 4, height: 30, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(slot.name.of(lang), style: TodayType.bodyStrong),
              Text(slot.range, style: TodayType.caption.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
            ]),
          ),
          if (_starred(slot)) const Padding(padding: EdgeInsets.only(right: 8), child: Icon(Icons.star_rounded, size: 18, color: Night.gold)),
          Text(natureName(s, slot.nature), style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
          _slotWhy(slot, detail.date, s),
        ]),
      );
    }

    Widget group(String title, Iterable<ChoghadiyaSlot> slots) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 6, bottom: 8), child: Text(title.toUpperCase(), style: TodayType.label.copyWith(color: Night.muted))),
          for (final x in slots) row(x),
        ]);

    // One segment per slot, as wide as it is long.
    Widget dayBar() => Padding(
          padding: const EdgeInsets.symmetric(vertical: Gap.s),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: SizedBox(
              height: 12,
              child: Row(children: [
                for (final x in detail.choghadiya)
                  Expanded(
                    flex: x.endAt.difference(x.startAt).inMinutes.clamp(1, 1000),
                    child: Container(margin: const EdgeInsets.only(right: 2), color: natureColor(x.nature).withValues(alpha: identical(x, current) ? 1 : .75)),
                  ),
              ]),
            ),
          ),
        );

    return TodayCard(
      key: const ValueKey('mu-timeline'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.choghadiyaDay, style: TodayType.bodyStrong),
        const SizedBox(height: 2),
        Text(s.sunriseSunset(detail.sunrise, detail.sunset), style: TodayType.caption),
        dayBar(),
        if (_open) ...[
          group(s.slotsDay, detail.choghadiya.where((x) => !x.night)),
          group(s.slotsNight, detail.choghadiya.where((x) => x.night)),
        ],
        InkWell(
          key: const ValueKey('mu-timeline-toggle'),
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _open = !_open),
          child: SizedBox(height: 40, width: double.infinity, child: Center(child: Text(_open ? s.showLess : s.seeAllSlots, style: TodayType.bodyStrong.copyWith(color: Night.muted)))),
        ),
      ]),
    );
  }
}

/// Rahu Kaal, Yamaganda, Gulika Kaal and Abhijit Muhurat.
class _SpecialTimes extends StatelessWidget {
  const _SpecialTimes({required this.detail, required this.lang, required this.s});
  final MuhurtaDetail detail;
  final String lang;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('mu-special'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.specialTimes, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        for (final x in detail.spans)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: x.key == 'abhijit' ? Night.teal : Night.rose)),
              const SizedBox(width: 12),
              Expanded(child: Text(x.name.of(lang), style: const TextStyle(fontSize: 14.5))),
              Text(x.range, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, fontFeatures: [FontFeature.tabularFigures()])),
            ]),
          ),
      ]),
    );
  }
}

/// The 15 muhurtas of the daytime, from sunrise, each good or not; the one running now is outlined.
class _FifteenMuhurtas extends StatelessWidget {
  const _FifteenMuhurtas({required this.detail, required this.now, required this.lang, required this.s});
  final MuhurtaDetail detail;
  final DateTime now;
  final String lang;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    DayMuhurta? current;
    for (final m in detail.muhurtas) {
      if (m.covers(now)) current = m;
    }
    return Container(
      key: const ValueKey('mu-fifteen'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(s.fifteenTitle, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
          if (current != null) Text(s.muhurtaOf(current.number), key: const ValueKey('mu-fifteen-now'), style: const TextStyle(color: Night.muted, fontSize: 12.5)),
        ]),
        const SizedBox(height: 10),
        for (final m in detail.muhurtas)
          Container(
            key: ValueKey('mu-m-${m.number}'),
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: natureColor(m.good ? 'good' : 'bad').withValues(alpha: identical(m, current) ? .16 : .06),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: identical(m, current) ? natureColor(m.good ? 'good' : 'bad') : Colors.transparent, width: 1.4),
            ),
            child: Row(children: [
              SizedBox(width: 26, child: Text('${m.number}', style: const TextStyle(color: Night.muted, fontWeight: FontWeight.w700))),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.name.of(lang), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                  Text(m.range, style: const TextStyle(color: Night.muted, fontSize: 12.5, fontFeatures: [FontFeature.tabularFigures()])),
                ]),
              ),
              Text(m.good ? s.natureGood : s.natureBad, style: TextStyle(color: natureColor(m.good ? 'good' : 'bad'), fontWeight: FontWeight.w700, fontSize: 12)),
            ]),
          ),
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
    final weekdays = [for (var i = 0; i < 7; i++) _fmt('E', DateTime(2024, 1, 7 + i), lang)];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            IconButton(key: const ValueKey('mu-month-prev'), onPressed: () => _move(-1), icon: const Icon(Icons.chevron_left_rounded)),
            Expanded(child: Text(_fmt('MMMM y', first, lang), key: const ValueKey('mu-month-title'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
            IconButton(key: const ValueKey('mu-month-next'), onPressed: () => _move(1), icon: const Icon(Icons.chevron_right_rounded)),
          ]),
          Row(children: [for (final w in weekdays) Expanded(child: Text(w.toUpperCase(), textAlign: TextAlign.center, style: const TextStyle(fontSize: 10.5, color: Night.muted, fontWeight: FontWeight.w600)))]),
          const SizedBox(height: 6),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.05,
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
                      Text('$n', style: TextStyle(fontWeight: FontWeight.w700, color: _same(DateTime(_year, _month, n), widget.selected) ? Night.night950 : null)),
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
