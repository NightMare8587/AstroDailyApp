import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_client.dart' show ApiException;
import '../../core/api/models.dart' show Place;
import '../../core/api/muhurta.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../me/city_picker.dart' show CityPicker;
import '../premium/lock_card.dart';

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
    if (picked != null) ref.read(muhurtaWhereProvider.notifier).setPlace(picked.place);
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
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(color: on ? Colors.white : Night.surfaceRaised, borderRadius: BorderRadius.circular(99)),
          child: Text(_taskName(s, id), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: on ? Night.night950 : Night.text)),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Night.night950,
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, title: Text(s.muhurta, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
          Wrap(spacing: 8, runSpacing: 8, children: [for (final id in _tasks) chip(id)]),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: GestureDetector(
              key: const ValueKey('muhurta-place'),
              onTap: _pickPlace,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(99), border: Border.all(color: Night.line)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.place_outlined, size: 16, color: Night.cyan),
                  const SizedBox(width: 6),
                  Flexible(child: Text(where.place?.label(lang) ?? s.homeCity, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                  const Icon(Icons.expand_more_rounded, size: 18, color: Night.muted),
                ]),
              ),
            ),
          ),
          if (_task == 'travel') ...[
            const SizedBox(height: 10),
            Text(s.directionOfTravel, style: const TextStyle(color: Night.muted, fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (id, label) in [('east', s.dirEast), ('south', s.dirSouth), ('west', s.dirWest), ('north', s.dirNorth)])
                GestureDetector(
                  key: ValueKey('direction-$id'),
                  // Choosing the one that is already chosen clears it: a direction is optional.
                  onTap: () => ref.read(muhurtaWhereProvider.notifier).setDirection(where.direction == id ? null : id),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: where.direction == id ? Night.violet.withValues(alpha: .28) : Night.surface,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: where.direction == id ? Night.violet : Night.line),
                    ),
                    child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
                ),
            ]),
          ],
          const SizedBox(height: 14),
          if (locked)
            LockCard(key: const ValueKey('muhurta-locked'), title: s.muhurtaLocked, line: s.seePremium)
          else ...[
            _DateCard(task: _task, selected: _selected, lang: lang, detail: detail.value, onSelect: _select, onMonth: _openMonth),
            const SizedBox(height: 14),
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
          Text(s.muhurtaNote, style: const TextStyle(color: Night.muted, fontSize: 11.5, height: 1.5)),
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
          child: Container(width: 44, height: 56, decoration: BoxDecoration(color: Night.surfaceRaised, borderRadius: BorderRadius.circular(14)), child: Icon(icon)),
        );

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: Night.line)),
      child: Column(children: [
        Row(children: [
          arrow(Icons.chevron_left_rounded, 'mu-prev', -1),
          const SizedBox(width: 8),
          Expanded(
            child: InkWell(
              key: const ValueKey('mu-month'),
              borderRadius: BorderRadius.circular(14),
              onTap: onMonth,
              child: Container(
                constraints: const BoxConstraints(minHeight: 56),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: Night.teal.withValues(alpha: .5))),
                child: Row(children: [
                  const Icon(Icons.calendar_month_rounded, size: 20, color: Night.teal),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_fmt('EEE, d MMM y', selected, lang), key: const ValueKey('mu-date'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                      if (sub.isNotEmpty) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Night.muted, fontSize: 12)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
          const SizedBox(width: 8),
          arrow(Icons.chevron_right_rounded, 'mu-next', 1),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          for (final d in days)
            Expanded(
              child: GestureDetector(
                key: ValueKey('mu-strip-${d.month}-${d.day}'),
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelect(d),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(color: _same(d, selected) ? Colors.white : null, borderRadius: BorderRadius.circular(16)),
                  child: Column(children: [
                    Text(_fmt('E', d, lang), style: TextStyle(fontSize: 11.5, color: _same(d, selected) ? Night.night950 : Night.muted)),
                    const SizedBox(height: 4),
                    Text('${d.day}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _same(d, selected) ? Night.night950 : null)),
                    const SizedBox(height: 5),
                    Builder(builder: (_) {
                      final r = ratingOf(d);
                      return Container(key: ValueKey('mu-dot-${d.month}-${d.day}'), width: 6, height: 6, decoration: BoxDecoration(shape: BoxShape.circle, color: r == null ? Colors.transparent : ratingColor(r)));
                    }),
                  ]),
                ),
              ),
            ),
        ]),
      ]),
    );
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
      if (current != null) ...[
        _NowCard(slot: current, next: next, now: now, lang: lang, s: s),
        const SizedBox(height: 14),
      ],
      _BestCard(detail: detail, task: task, lang: lang, s: s),
      const SizedBox(height: 14),
      _Timeline(detail: detail, current: current, lang: lang, s: s),
      const SizedBox(height: 14),
      _SpecialTimes(detail: detail, lang: lang, s: s),
      const SizedBox(height: 14),
      _FifteenMuhurtas(detail: detail, now: now, lang: lang, s: s),
    ]);
  }
}

/// The choghadiya running now: a ring that empties as it passes, its name, how long it has left, and what comes next.
class _NowCard extends StatelessWidget {
  const _NowCard({required this.slot, required this.next, required this.now, required this.lang, required this.s});
  final ChoghadiyaSlot slot;
  final ChoghadiyaSlot? next;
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
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [color.withValues(alpha: .28), Night.surface]),
        border: Border.all(color: color.withValues(alpha: .35)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
          const SizedBox(width: 8),
          Text(s.choghadiyaNow.toUpperCase(), style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          SizedBox(
            width: 124,
            height: 124,
            child: CustomPaint(
              painter: _RingPainter(fraction, color),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(slot.name.en, key: const ValueKey('mu-now-name'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  if (lang == 'hi' || slot.name.hi.isNotEmpty) Text(lang == 'hi' ? slot.name.en : slot.name.hi, style: const TextStyle(color: Night.muted, fontSize: 12)),
                ]),
              ),
            ),
          ),
          const SizedBox(width: 18),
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
              Text('$hours:$minutes', key: const ValueKey('mu-now-left'), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w300, fontFeatures: [FontFeature.tabularFigures()])),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        Text(slot.meaning.of(lang), style: const TextStyle(fontSize: 14, height: 1.45, color: Night.muted)),
        if (next != null) ...[
          const SizedBox(height: 14),
          Container(
            key: const ValueKey('mu-next-slot'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: .05), borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Text(s.nextLabel.toUpperCase(), style: const TextStyle(color: Night.muted, fontSize: 11.5, letterSpacing: 1)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${next!.name.of(lang)} · ${next!.range}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  Text(natureName(s, next!.nature), style: TextStyle(color: natureColor(next!.nature), fontSize: 12.5)),
                ]),
              ),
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

/// The task's verdict for the day and its best windows with the reasons.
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
    return Container(
      key: const ValueKey('mu-best'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: color.withValues(alpha: .4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('${s.bestForTitle}: ${_taskName(s, task)}', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(color: color.withValues(alpha: .16), borderRadius: BorderRadius.circular(99)),
            child: Text(_ratingName(s, t.rating), key: const ValueKey('mu-rating'), style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
          ),
        ]),
        const SizedBox(height: 10),
        if (t.isAvoid)
          for (final r in t.avoid) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(r.of(lang), style: const TextStyle(color: Night.muted, fontSize: 13.5, height: 1.4)))
        else if (t.windows.isEmpty)
          Text(s.muhurtaNoWindow, style: const TextStyle(color: Night.muted, fontSize: 13.5))
        else
          for (final w in t.windows) ...[
            Text(w.range, key: ValueKey('mu-window-${w.start}'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()])),
            for (final r in w.reasons) Text('· ${r.of(lang)}', style: const TextStyle(color: Night.muted, fontSize: 12.5, height: 1.4)),
            const SizedBox(height: 8),
          ],
      ]),
    );
  }
}

/// Every choghadiya of the day and the night, coloured by how good it is, the current one outlined and the ones that
/// overlap the task's best windows starred.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.detail, required this.current, required this.lang, required this.s});
  final MuhurtaDetail detail;
  final ChoghadiyaSlot? current;
  final String lang;
  final Strings s;

  bool _starred(ChoghadiyaSlot slot) => detail.task.windows.any((w) => w.startAt.isBefore(slot.endAt) && w.endAt.isAfter(slot.startAt));

  @override
  Widget build(BuildContext context) {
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
              Text(slot.name.of(lang), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
              Text(slot.range, style: const TextStyle(color: Night.muted, fontSize: 12.5, fontFeatures: [FontFeature.tabularFigures()])),
            ]),
          ),
          if (_starred(slot)) const Padding(padding: EdgeInsets.only(right: 8), child: Icon(Icons.star_rounded, size: 18, color: Night.gold)),
          Text(natureName(s, slot.nature), style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
        ]),
      );
    }

    Widget group(String title, Iterable<ChoghadiyaSlot> slots) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 6, bottom: 8), child: Text(title.toUpperCase(), style: const TextStyle(color: Night.muted, fontSize: 11.5, letterSpacing: 1))),
          for (final x in slots) row(x),
        ]);

    return Container(
      key: const ValueKey('mu-timeline'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: Night.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.choghadiyaDay, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(s.sunriseSunset(detail.sunrise, detail.sunset), style: const TextStyle(color: Night.muted, fontSize: 12.5)),
        group(s.slotsDay, detail.choghadiya.where((x) => !x.night)),
        group(s.slotsNight, detail.choghadiya.where((x) => x.night)),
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
      decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: Night.line)),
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
      decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: Night.line)),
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
