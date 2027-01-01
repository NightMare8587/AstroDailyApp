import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/calendar.dart';
import '../../core/api/chat.dart';
import '../../core/state/billing.dart' show isPremiumProvider;
import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../feature_open.dart';
import '../premium/paywall_page.dart';
import '../premium/premium_button.dart';
import '../today/ask_bar.dart';
import '../today/today_style.dart';
import 'date_check_page.dart';
import 'day_page.dart';
import 'fasts_page.dart';
import 'muhurta_page.dart';
import 'week_page.dart';

const _good = Night.teal;
const _easy = Night.rose;
const _full = Night.gold;
const _newMoon = Night.cyan;

/// The colour that marks a day: a full or new moon, a good day, a go-easy day. Null for an ordinary day.
Color? ringFor(CalendarDay d) => d.moon == 'full' ? _full : d.moon == 'new' ? _newMoon : d.isGood ? _good : d.isEasy ? _easy : null;

/// The small dot under a day number. Locked days have none.
Color? _dotFor(CalendarDay d) => d.locked ? null : (ringFor(d) ?? Night.muted.withValues(alpha: .6));

/// The person's own calendar: the whole month at once, a dot under each day (good, go easy, full moon, new moon), the
/// selected day's summary, and the tools (Muhurta, the week ahead, the date check, fasts and reminders). Tapping a day
/// selects it; its link opens the day on Today when Today can show it (the next five days), else on its own page.
class CalendarPage extends ConsumerStatefulWidget {
  const CalendarPage({super.key});
  @override
  ConsumerState<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends ConsumerState<CalendarPage> {
  late int _year = DateTime.now().year;
  late int _month = DateTime.now().month;
  late DateTime _selected = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);

  /// Selects [d] and brings its month along.
  void _select(DateTime d) => setState(() {
        _selected = d;
        _year = d.year;
        _month = d.month;
      });

  void _moveMonth(int by) {
    final d = DateTime(_year, _month + by);
    final last = DateTime(d.year, d.month + 1, 0).day;
    _select(DateTime(d.year, d.month, _selected.day > last ? last : _selected.day));
  }

  String _fmt(String pattern, DateTime d, String lang) {
    try {
      return DateFormat(pattern, lang == 'hi' ? 'hi' : 'en').format(d);
    } catch (_) {
      return '${d.year}-${d.month.toString().padLeft(2, '0')}'; // locale data missing: a plain label rather than a crash
    }
  }

  /// Opens [d]: a locked day is the Premium page; one of the next five days is Today at that day; any other day has its own page.
  void _open(CalendarDay d) {
    if (d.locked) {
      PaywallPage.openLocked(context, 'day', source: 'calendar_day', date: d.date);
      return;
    }
    final now = DateTime.now();
    final ahead = d.date.difference(DateTime(now.year, now.month, now.day)).inDays;
    if (ahead >= 0 && ahead <= 4) {
      recordFeatureOpen(context, 'day');
      ref.read(dayOffsetProvider.notifier).set(ahead);
      Navigator.of(context).popUntil((r) => r.isFirst); // back to Today, which now shows that day
      return;
    }
    openFeature(context, 'day', (_) => DayPage(day: d));
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final lang = settings.lang;
    final data = ref.watch(calendarProvider((_year, _month)));
    final today = DateTime.now();
    CalendarDay? dayOf(DateTime d) => ref.watch(calendarProvider((d.year, d.month))).value?.day(d.day);

    // One day: its number, a dot, an outline when selected, a soft fill when it is today.
    Widget cell(CalendarDay d) {
      final date = d.date;
      final isToday = date.year == today.year && date.month == today.month && date.day == today.day;
      final selected = date == _selected;
      final dot = _dotFor(d);
      return GestureDetector(
        key: ValueKey('cal-day-${date.day}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _select(date),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: isToday ? Night.surfaceRaised : null,
            border: selected ? Border.all(color: Night.violet, width: 1.5) : null,
          ),
          child: Stack(alignment: Alignment.center, children: [
            Column(mainAxisSize: MainAxisSize.min, children: [
              // A day only a paying account can read is dimmed; the day summary links to Premium.
              Text(
                '${date.day}',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.3,
                  color: d.locked ? Night.muted.withValues(alpha: .5) : Night.text,
                  fontWeight: isToday || selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
              const SizedBox(height: 4),
              Container(width: 6, height: 6, decoration: BoxDecoration(shape: BoxShape.circle, color: dot ?? Colors.transparent)),
            ]),
            if (d.festivals.isNotEmpty) Positioned(top: 4, right: 6, child: Container(key: ValueKey('cal-fest-${date.day}'), width: 4, height: 4, decoration: const BoxDecoration(shape: BoxShape.circle, color: _full))),
          ]),
        ),
      );
    }

    final monthStart = DateTime(_year, _month);
    final lead = monthStart.weekday % 7; // Mon=1 .. Sun=7 -> Sun=0; Sunday first, like the wall calendar in India
    final weekdays = [for (var i = 0; i < 7; i++) _fmt('EEEEE', DateTime(2024, 1, 7 + i), lang)];

    Widget monthGrid() => KeyedSubtree(
          key: const ValueKey('cal-month-grid'),
          child: data.when(
            loading: () => const SizedBox(height: 240, child: Center(child: CircularProgressIndicator())),
            error: (e, _) => SizedBox(
              height: 240,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(s.loadError, key: const ValueKey('cal-error')),
                TextButton(key: const ValueKey('cal-retry'), onPressed: () => ref.invalidate(calendarProvider((_year, _month))), child: Text(s.retry)),
              ]),
            ),
            data: (m) {
              final cells = <Widget>[
                for (var i = 0; i < lead; i++) const SizedBox.shrink(),
                for (final d in m.days) cell(d),
              ];
              return Column(
                children: [
                  for (var start = 0; start < cells.length; start += 7)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Row(
                        children: [
                          for (var col = 0; col < 7; col++)
                            Expanded(
                              child: start + col < cells.length
                                  ? ConstrainedBox(
                                      constraints: const BoxConstraints(minHeight: 38),
                                      child: cells[start + col],
                                    )
                                  : const SizedBox.shrink(),
                            ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        );

    // The month header and the grid. Sideways swipes turn the month.
    final calendarSection = GestureDetector(
      key: const ValueKey('cal-card'),
      behavior: HitTestBehavior.opaque, // a swipe that starts on an empty day cell counts too
      onHorizontalDragEnd: (e) {
        final v = e.primaryVelocity ?? 0;
        if (v.abs() > 200) _moveMonth(v < 0 ? 1 : -1);
      },
      child: Column(children: [
        Row(children: [
          IconButton(key: const ValueKey('cal-prev'), onPressed: () => _moveMonth(-1), icon: const Icon(Icons.chevron_left_rounded)),
          Expanded(
            child: Text(
              _fmt('MMMM y', monthStart, lang),
              key: const ValueKey('cal-month'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Night.text),
            ),
          ),
          IconButton(key: const ValueKey('cal-next'), onPressed: () => _moveMonth(1), icon: const Icon(Icons.chevron_right_rounded)),
        ]),
        const SizedBox(height: Gap.s),
        Row(children: [
          for (final w in weekdays)
            Expanded(
              child: Text(
                w,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: Night.muted),
              ),
            ),
        ]),
        const SizedBox(height: Gap.s),
        monthGrid(),
      ]),
    );

    Widget legendItem(Color c, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 7, height: 7, decoration: BoxDecoration(shape: BoxShape.circle, color: c)),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: Night.muted),
            ),
          ),
        ]);

    final monthDays = data.value?.days ?? const <CalendarDay>[];
    final hasFullMoon = monthDays.any((d) => d.moon == 'full');
    final hasNewMoon = monthDays.any((d) => d.moon == 'new');

    // ---- selected day summary without a card
    Widget selectedSection() {
      final d = dayOf(_selected);
      if (d == null) return const SizedBox(height: 100);
      final isToday = DateUtils.isSameDay(d.date, today);
      final dateLabel = isToday
          ? '${s.calTodayPrefix}, ${_fmt('d MMMM', d.date, lang)}'
          : _fmt('EEEE, d MMMM', d.date, lang);
      final eventOrTithi = d.festivals.isNotEmpty
          ? d.festivals.map((f) => f.of(lang)).join(' · ')
          : d.special != null
              ? s.special(d.special)
              : d.tithiName.of(lang);
      final pakshaLabel = d.paksha == 'shukla' ? s.shukla : s.krishna;
      final detailLine = '$eventOrTithi · $pakshaLabel';
      final (verdict, verdictColor) = d.isGood
          ? (s.goodDay, _good)
          : d.isEasy
              ? (s.goEasyTime, _easy)
              : (s.steadyDay, Night.violet);

      return Column(
        key: const ValueKey('cal-selected'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            dateLabel,
            key: const ValueKey('cal-selected-date'),
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w400, color: Night.muted),
          ),
          if (!d.locked) ...[
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        verdict,
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          color: verdictColor,
                          height: 1.08,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text.rich(
                  TextSpan(
                    children: lang == 'hi'
                        ? [
                            TextSpan(
                              text: '${s.weekScoreDenominator} ',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w400, color: Night.muted),
                            ),
                            TextSpan(
                              text: '${d.score}',
                              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: Night.text),
                            ),
                          ]
                        : [
                            TextSpan(
                              text: '${d.score}',
                              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: Night.text),
                            ),
                            TextSpan(
                              text: ' ${s.weekScoreDenominator}',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w400, color: Night.muted),
                            ),
                          ],
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 4),
          Text(
            detailLine,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w400, color: Night.muted, height: 1.35),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: InkWell(
              key: const ValueKey('cal-open-day'),
              onTap: () => _open(d),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                child: Text(
                  d.locked ? s.calUnlockDay : s.calSeeDay,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Night.violet,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    Widget toolRow(String keyName, String title, VoidCallback onTap) => InkWell(
          key: ValueKey(keyName),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w400,
                      color: Night.text,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                const Icon(Icons.chevron_right_rounded, size: 20, color: Night.muted),
              ],
            ),
          ),
        );

    Widget festivalList(CalendarMonth m) {
      final withFestival = [for (final d in m.days) if (d.festivals.isNotEmpty) d];
      if (withFestival.isEmpty) return const SizedBox.shrink();
      return Padding(
        key: const ValueKey('cal-festivals'),
        padding: const EdgeInsets.only(top: Gap.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.festivals,
              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: Night.text),
            ),
            const SizedBox(height: 4),
            for (final d in withFestival)
              InkWell(
                key: ValueKey('cal-fest-row-${d.date.day}'),
                onTap: () => _select(d.date),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    SizedBox(
                      width: 56,
                      child: Text(
                        _fmt('d MMM', d.date, lang),
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w400, color: Night.muted),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        d.festivals.map((f) => f.of(lang)).join(' · '),
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w400, color: Night.text),
                      ),
                    ),
                  ]),
                ),
              ),
          ],
        ),
      );
    }

    final premium = ref.watch(isPremiumProvider);
    final anyLocked = data.value?.days.any((d) => d.locked) ?? false;
    final showUnlock = data.hasValue && (premium == false || (premium != true && anyLocked));

    return StarryScaffold(
      title: Text(s.calendar, style: TodayType.title.copyWith(fontWeight: FontWeight.w600)),
      bottomNavigationBar: AskPageBar(
        hint: s.askThisDate,
        topic: () {
          final d = dayOf(_selected);
          return AskTopic(
            source: 'calendar',
            label: _fmt('EEEE, d MMMM', _selected, lang),
            note: d == null || d.locked ? '' : '${d.tithiName.en}, ${d.paksha} paksha. AstroDaily scores the day ${d.score} out of 5.${d.festivals.isEmpty ? '' : ' ${d.festivals.map((f) => f.en).join(', ')}.'}',
            starters: s.askStarters('calendar'),
          );
        }(),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(Gap.m, 4, Gap.m, Gap.l),
              children: [
                calendarSection,
                const SizedBox(height: 12),
                Wrap(
                  key: const ValueKey('cal-legend'),
                  spacing: Gap.m,
                  runSpacing: Gap.s,
                  children: [
                    legendItem(_good, s.goodDay),
                    legendItem(_easy, s.easyDay),
                    if (hasFullMoon) legendItem(_full, s.fullMoon),
                    if (hasNewMoon) legendItem(_newMoon, s.newMoon),
                  ],
                ),
                const SizedBox(height: 14),
                const Divider(height: 1, color: Night.line),
                const SizedBox(height: 16),
                selectedSection(),
                const SizedBox(height: 16),
                const Divider(height: 1, color: Night.line),
                toolRow('open-muhurta', s.muhurta, () => openFeature(context, 'muhurta', (_) => const MuhurtaPage())),
                const Divider(height: 1, color: Night.line),
                toolRow('open-week', s.weekAhead, () => openFeature(context, 'week', (_) => WeekPage(start: WeekPage.startFor(DateTime.now())))),
                const Divider(height: 1, color: Night.line),
                toolRow('open-datecheck', s.dcShort, () => openFeature(context, 'date_check', (_) => const DateCheckPage())),
                const Divider(height: 1, color: Night.line),
                toolRow('open-fasts', s.calFastsTool, () => openFeature(context, 'fasts', (_) => const FastsPage())),
                const Divider(height: 1, color: Night.line),
                if (data.value != null) festivalList(data.value!),
              ],
            ),
          ),
          if (showUnlock)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: PremiumButton(
                actionKey: const ValueKey('cal-unlock'),
                label: s.calUnlockScores,
                onTap: () => PaywallPage.openLocked(context, 'calendar'),
              ),
            ),
        ],
      ),
    );
  }
}
