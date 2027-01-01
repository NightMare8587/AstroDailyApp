import 'package:flutter/material.dart';

import '../../core/api/muhurta.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../today/today_style.dart';
import 'muhurta_labels.dart';

Color _natureColor(String nature) => switch (nature) {
      'good' => Night.teal,
      'neutral' => Night.gold,
      _ => Night.rose,
    };

String _natureName(Strings s, String nature) => switch (nature) {
      'good' => s.natureGood,
      'neutral' => s.natureNeutral,
      _ => s.natureBad,
    };

/// The day's panchang for reference: all 16 choghadiya with their names, the special times and the 15 muhurtas.
class PanchangPage extends StatelessWidget {
  const PanchangPage({super.key, required this.detail, required this.s});
  final MuhurtaDetail detail;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return StarryScaffold(
      title: Text(s.panchangTitle, style: TodayType.title.copyWith(fontWeight: FontWeight.w600)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Text(formatMuhurtaDate('EEEE, d MMMM y', detail.date, s.lang), style: TodayType.caption),
          const SizedBox(height: 10),
          if (detail.choghadiya.isNotEmpty) _Choghadiya(detail: detail, now: now, s: s),
          if (detail.spans.isNotEmpty) ...[
            const SizedBox(height: 14),
            _SpecialTimes(detail: detail, lang: s.lang, s: s),
          ],
          if (detail.muhurtas.isNotEmpty) ...[
            const SizedBox(height: 14),
            _FifteenMuhurtas(detail: detail, now: now, lang: s.lang, s: s),
          ],
        ],
      ),
    );
  }
}

class _Choghadiya extends StatelessWidget {
  const _Choghadiya({required this.detail, required this.now, required this.s});
  final MuhurtaDetail detail;
  final DateTime now;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    final current = detail.slotAt(now);
    Widget row(ChoghadiyaSlot slot) {
      final color = _natureColor(slot.nature);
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
          Expanded(
            flex: 2,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(slot.name.of(s.lang), style: TodayType.bodyStrong),
              Text(slot.range, style: TodayType.caption.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
            ]),
          ),
          Flexible(child: Text(_natureName(s, slot.nature), textAlign: TextAlign.end, style: TextStyle(color: color, fontWeight: FontWeight.w500, fontSize: 12))),
        ]),
      );
    }

    Widget group(String title, Iterable<ChoghadiyaSlot> slots) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 10, bottom: 8), child: Text(title.toUpperCase(), style: TodayType.label.copyWith(fontWeight: FontWeight.w600, color: Night.muted))),
          for (final x in slots) row(x),
        ]);

    return TodayCard(
      key: const ValueKey('mu-choghadiya'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.choghadiyaDay, style: TodayType.bodyStrong.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        if ((detail.sunrise, detail.sunset) case (final rise?, final set?)) Text(s.sunriseSunset(rise, set), style: TodayType.caption),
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
      decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.specialTimes, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        for (final x in detail.spans)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: x.key == 'abhijit' ? Night.teal : Night.rose)),
              const SizedBox(width: 12),
              Expanded(child: Text(x.name.of(lang), style: const TextStyle(fontSize: 14.5))),
              Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(x.range, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w400, fontSize: 14, fontFeatures: [FontFeature.tabularFigures()])),
                ),
              ),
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
          Expanded(child: Text(s.fifteenTitle, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
          if (current != null)
            Flexible(child: Text(s.muhurtaOf(current.number), key: const ValueKey('mu-fifteen-now'), textAlign: TextAlign.end, style: const TextStyle(color: Night.muted, fontSize: 12.5))),
        ]),
        const SizedBox(height: 10),
        for (final m in detail.muhurtas)
          Container(
            key: ValueKey('mu-m-${m.number}'),
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: _natureColor(m.good ? 'good' : 'bad').withValues(alpha: identical(m, current) ? .16 : .06),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: identical(m, current) ? _natureColor(m.good ? 'good' : 'bad') : Colors.transparent, width: 1.4),
            ),
            child: Row(children: [
              SizedBox(width: 26, child: Text('${m.number}', style: const TextStyle(color: Night.muted, fontWeight: FontWeight.w400))),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.name.of(lang), style: const TextStyle(fontWeight: FontWeight.w400, fontSize: 14.5)),
                  Text(m.range, style: const TextStyle(color: Night.muted, fontSize: 12.5, fontFeatures: [FontFeature.tabularFigures()])),
                ]),
              ),
              Flexible(child: Text(m.good ? s.natureGood : s.natureBad, textAlign: TextAlign.end, style: TextStyle(color: _natureColor(m.good ? 'good' : 'bad'), fontWeight: FontWeight.w500, fontSize: 12))),
            ]),
          ),
      ]),
    );
  }
}
