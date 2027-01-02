import 'package:flutter/material.dart';

import '../../core/api/fasts.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';
import '../today/today_style.dart';
import 'fast_moon.dart';
import 'muhurta_labels.dart';

const fastOrder = ['ekadashi', 'pradosh', 'sankashti', 'purnima'];

class FastsScheduleView extends StatelessWidget {
  const FastsScheduleView({
    super.key,
    required this.data,
    required this.now,
    required this.cityLabel,
    required this.remindersOff,
    required this.onToggle,
    required this.s,
  });

  final FastsSchedule data;
  final DateTime now;
  final String cityLabel;
  final bool remindersOff;
  final ValueChanged<String>? onToggle;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    final days = [
      for (final fast in [?data.ongoing, ...data.fasts])
        if ((data.kept.isEmpty || data.kept.contains(fast.kind)) &&
            (fast.parana?.endAt?.isAfter(now) ?? true))
          fast,
    ];
    final next = days.firstOrNull;
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.m, Gap.s, Gap.m, Gap.l),
      children: [
        if (next != null) ...[
          Row(
            key: _fastKey(next),
            spacing: Gap.m,
            children: [
              Expanded(
                child: _FastText(fast: next, s: s, hero: true),
              ),
              FastMoon(fast: next, size: 96),
            ],
          ),
          const SizedBox(height: Gap.l),
        ],
        Text(s.fastsPickLine, style: TodayType.bodyStrong),
        const SizedBox(height: Gap.s),
        for (var row = 0; row < 2; row++) ...[
          IntrinsicHeight(
            child: Row(
              spacing: Gap.s,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final kind in fastOrder.skip(row * 2).take(2))
                  Expanded(
                    child: _FastChoice(
                      key: ValueKey('fast-pick-$kind'),
                      label: s.fastName(kind),
                      selected: data.kept.contains(kind),
                      onTap: onToggle == null
                          ? null
                          : () => onToggle?.call(kind),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Gap.s),
        ],
        if (remindersOff) Text(s.fastsReminderNote, style: TodayType.caption),
        const SizedBox(height: Gap.m),
        Row(
          spacing: Gap.s,
          children: [
            Expanded(child: Text(s.fastsUpcoming, style: TodayType.caption)),
            Flexible(
              child: Text(
                cityLabel,
                key: const ValueKey('fasts-city'),
                style: TodayType.caption,
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
        if (next == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Gap.m),
            child: Text(s.fastsEmpty, style: TodayType.caption),
          )
        else
          for (final (index, fast) in days.skip(1).indexed) ...[
            if (index > 0) const Divider(height: 1, color: Night.line),
            Padding(
              key: _fastKey(fast),
              padding: const EdgeInsets.symmetric(vertical: Gap.s),
              child: Row(
                spacing: Gap.s,
                children: [
                  FastMoon(fast: fast, size: 26),
                  Expanded(
                    child: _FastText(fast: fast, s: s),
                  ),
                  Flexible(
                    child: Text(
                      formatMuhurtaDate('EEE, d MMM', fast.date, s.lang),
                      style: TodayType.caption.copyWith(color: Night.gold),
                      textAlign: TextAlign.end,
                    ),
                  ),
                ],
              ),
            ),
          ],
        const SizedBox(height: Gap.m),
        Text(
          s.fastsTraditionNote,
          key: const ValueKey('fasts-tradition-note'),
          style: TodayType.caption,
        ),
      ],
    );
  }
}

ValueKey<String> _fastKey(FastDay fast) => ValueKey(
  'fast-card-${fast.kind}-${formatMuhurtaDate('yyyy-MM-dd', fast.date, 'en')}',
);

class _FastChoice extends StatelessWidget {
  const _FastChoice({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Night.night950 : Night.text;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? Night.text : Night.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: Gap.s,
              ),
              child: Row(
                spacing: Gap.s,
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: TodayType.bodyStrong.copyWith(color: color),
                    ),
                  ),
                  Icon(
                    selected
                        ? Icons.check_rounded
                        : Icons.notifications_none_rounded,
                    size: 18,
                    color: selected ? color : Night.muted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FastText extends StatelessWidget {
  const _FastText({required this.fast, required this.s, this.hero = false});
  final FastDay fast;
  final Strings s;
  final bool hero;

  String? get timing {
    String range(FastWindow window) =>
        window.end == null ? window.start : '${window.start}–${window.end}';
    if (fast.parana case final window?) {
      final date = formatMuhurtaDate('EEE, d MMM', window.date, s.lang);
      final time = window.end == null
          ? s.fastsAfterSunrise(window.start)
          : range(window);
      return '${s.fastsParana}: $date · $time';
    }
    if (fast.pradoshKaal case final window?) {
      return '${s.fastsPradoshKaal}: ${range(window)}';
    }
    if (fast.moonrise case final time?) return '${s.fastsMoonrise}: $time';
    return null;
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (hero)
        Text(
          formatMuhurtaDate('EEEE, d MMMM', fast.date, s.lang),
          style: TodayType.body.copyWith(color: Night.gold),
        ),
      Text(
        fast.name.of(s.lang),
        style: hero ? TodayType.hero : TodayType.bodyStrong,
      ),
      if (timing case final line?)
        Text(
          line.replaceAll('–', '\u2060–\u2060'),
          style: TodayType.caption,
          semanticsLabel: line,
        ),
    ],
  );
}
