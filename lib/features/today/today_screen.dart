import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/chat.dart';
import '../../core/api/models.dart';
import '../ask/ask_screen.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/auth.dart';
import '../../core/state/chart.dart' show primaryProfile;
import '../../core/state/providers.dart';
import '../../core/theme/planet_icon.dart';
import '../../core/theme/tokens.dart';
import '../auth/birth_details_page.dart';
import '../me/city_picker.dart';
import '../calendar/calendar_page.dart';
import '../inbox/inbox_page.dart';
import '../worship/worship_page.dart';
import '../me/moon_sign_picker.dart';
import '../premium/paywall_page.dart';
import '../../core/state/sky.dart';
import '../sky/sky_art.dart';
import '../sky/sky_page.dart';
import 'planet_story_page.dart';
import 'widgets.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final mode = ref.watch(todayModeProvider);
    if (mode == TodayMode.loading) {
      return const SafeArea(child: Center(child: CircularProgressIndicator()));
    }
    if (mode == TodayMode.needsSign) {
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: MoonSignPicker(
            title: s.chooseMoonSign,
            help: s.moonSignHelp,
            lang: settings.lang,
            onPick: (r) => ref.read(settingsProvider.notifier).setRashi(r),
          ),
        ),
      );
    }

    if (settings.homePlace == null && !settings.cityAsked) {
      // The city is needed (sunrise, sunset and the good and avoid times come from it), so there is no way to skip it.
      return SafeArea(
        child: CustomScrollView(slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                child: CityPicker(onPicked: (p) => ref.read(settingsProvider.notifier).setHomePlace(p)),
              ),
            ),
          ),
        ]),
      );
    }

    final card = ref.watch(cardProvider);
    final offset = ref.watch(dayOffsetProvider);
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async => ref.refresh(cardProvider.future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Row(children: [
              Expanded(child: Text(s.today, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 22))),
              if (ref.watch(authProvider).user != null)
                IconButton(
                  key: const ValueKey('open-inbox'),
                  tooltip: s.notifications,
                  onPressed: () async {
                    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const InboxPage()));
                    ref.invalidate(inboxProvider); // the dot is gone once they were read
                  },
                  icon: Badge(
                    isLabelVisible: (ref.watch(inboxProvider).value?.unread ?? 0) > 0,
                    smallSize: 9,
                    backgroundColor: Night.cyan,
                    child: const Icon(Icons.notifications_none_rounded, color: Night.muted),
                  ),
                ),
              if (mode == TodayMode.personal)
                IconButton(
                  key: const ValueKey('open-calendar'),
                  tooltip: s.calendar,
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CalendarPage())),
                  icon: const Icon(Icons.calendar_month_outlined, color: Night.muted),
                ),
              // On a very narrow phone with big text the chips shrink a little rather than push past the edge.
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: _Chips(offset: offset, today: s.today, tomorrow: s.tomorrow, onPick: (v) => ref.read(dayOffsetProvider.notifier).set(v)))),
            ]),
            const SizedBox(height: 16),
            if (offset == 0) const WorshipCard(),
            if (mode == TodayMode.rashi) const _AddBirthBanner(),
            card.when(
              loading: () => const Padding(padding: EdgeInsets.only(top: 120), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => _ErrorBox(message: s.loadError, retry: s.retry, onRetry: () => ref.invalidate(cardProvider)),
              data: (c) => c == null ? const SizedBox.shrink() : DayCardBody(card: c, lang: settings.lang, cityLabel: settings.homePlace?.label(settings.lang) ?? s.defaultCity, personal: mode == TodayMode.personal),
            ),
          ],
        ),
      ),
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips({required this.offset, required this.today, required this.tomorrow, required this.onPick});
  final int offset;
  final String today;
  final String tomorrow;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, int v) {
      final on = offset == v;
      return GestureDetector(
        onTap: () => onPick(v),
        child: Container(
          margin: const EdgeInsets.only(left: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(color: on ? Colors.white : Night.surfaceRaised, borderRadius: BorderRadius.circular(99)),
          child: Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: on ? Night.night950 : Night.text)),
        ),
      );
    }

    return Row(children: [chip(today, 0), chip(tomorrow, 1)]);
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.message, required this.retry, required this.onRetry});
  final String message;
  final String retry;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 60),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: Night.line)),
      child: Column(children: [
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 14),
        FilledButton(onPressed: onRetry, child: Text(retry)),
      ]),
    );
  }
}

/// The day's card: score, areas, times, suggestions and panchang. The Calendar opens the same body for any day.
class DayCardBody extends StatelessWidget {
  const DayCardBody({super.key, required this.card, required this.lang, required this.cityLabel, this.personal = false, this.showHoroscopeText = true});
  final DayCard card;
  final String lang;
  final String cityLabel;
  final bool personal;
  final bool showHoroscopeText; // the written paragraph is only for today and tomorrow

  String _dateLine() {
    final d = DateTime.tryParse(card.date);
    if (d == null) return card.date;
    try {
      return DateFormat(lang == 'hi' ? 'EEEE, d MMMM' : 'EEEE, d MMM', lang == 'hi' ? 'hi' : 'en').format(d);
    } catch (_) {
      return card.date; // locale data missing: show the plain date rather than break the card
    }
  }

  /// What the guide is told about this day: its date, score and the area scores. The day's own good-time facts are in the guide's own context.
  AskTopic _askTopic(Strings s) => AskTopic(
        source: showHoroscopeText ? 'today' : 'calendar',
        label: card.date,
        note: 'Day score ${card.score} out of 5. Areas: ${card.areas.map((a) => '${a.name.of('en')} ${a.score}').join(', ')}.',
        starters: s.askStarters(showHoroscopeText ? 'today' : 'calendar'),
      );

  @override
  Widget build(BuildContext context) {
    final s = Strings(lang);
    final sign = card.rashiName?.of(lang) ?? '';
    final best = card.best.isEmpty ? null : card.best.first;
    final avoid = card.rahuKaal;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_dateLine(), style: const TextStyle(color: Night.muted, fontSize: 13)),
            const SizedBox(height: 4),
            Text(sign.isEmpty ? s.yourDay : sign, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            if (personal) Text(s.personalCard.toUpperCase(), key: const ValueKey('personal-tag'), style: const TextStyle(color: Night.cyan, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
            const SizedBox(height: 6),
            _CityChip(label: cityLabel, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CityPickerPage()))),
          ]),
        ),
        ScoreRing(score: card.score, label: s.outOf5),
      ]),
      const SizedBox(height: 18),
      AreaBars(areas: card.areas, lang: lang),
      // The good time and the go-easy time matter most, so they come straight after the scores.
      if (best != null || avoid != null) ...[
        const SizedBox(height: 18),
        Row(children: [
          if (best != null) Expanded(child: TimeTile(caption: s.goodTime, window: best, color: Night.teal)),
          if (best != null && avoid != null) const SizedBox(width: 10),
          if (avoid != null) Expanded(child: TimeTile(caption: s.goEasyTime, window: avoid, color: Night.rose)),
        ]),
      ],
      if (personal) ...[
        const SizedBox(height: 14),
        Align(alignment: Alignment.centerLeft, child: AskAboutButton(topic: _askTopic(s))),
      ],
      if (personal && showHoroscopeText) ...[
        const SizedBox(height: 14),
        const _HoroscopeText(),
        const SizedBox(height: 12),
        const _PlanetsEntry(),
      ],
      const SizedBox(height: 14),
      SuggestionCard(title: s.suitsToday, color: Night.teal, items: card.dos),
      const SizedBox(height: 12),
      SuggestionCard(title: s.goEasyOn, color: Night.gold, items: card.donts),
      const SizedBox(height: 12),
      PanchangRow(p: card.panchang, s: s),
      if (personal) ...[
        const SizedBox(height: 12),
        const _SkyEntry(),
      ],
      const SizedBox(height: 16),
      if (lang == 'hi' && !card.translated)
        Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(s.englishWording, style: const TextStyle(color: Night.muted, fontSize: 11.5))),
      Text(card.disclaimer.of(lang), style: const TextStyle(color: Night.muted, fontSize: 11.5, height: 1.5)),
    ]);
  }
}

/// The way into the sky ahead: the next event as a teaser. Not offered until the sky has loaded something to show.
class _SkyEntry extends ConsumerWidget {
  const _SkyEntry();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final lang = ref.watch(settingsProvider).lang;
    final next = ref.watch(skyEventsProvider).value?.events.firstOrNull;
    if (next == null) return const SizedBox.shrink();
    final days = DateTime(next.when.toLocal().year, next.when.toLocal().month, next.when.toLocal().day).difference(DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day)).inDays;
    final when = days <= 0 ? s.today : (days == 1 ? s.tomorrow : s.skyDays(days));
    return Material(
      color: Night.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Night.line)),
      child: InkWell(
        key: const ValueKey('sky-entry'),
        borderRadius: BorderRadius.circular(20),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SkyPage())),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            SkyGlyph(next, size: 44),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.skyAhead, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text('${next.title(lang)} · $when', maxLines: 2, style: const TextStyle(color: Night.muted, fontSize: 13)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: Night.muted),
          ]),
        ),
      ),
    );
  }
}

/// The way into the day's swipeable planet cards. Only with a birth time: the planets' houses need it.
class _PlanetsEntry extends ConsumerWidget {
  const _PlanetsEntry();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final offset = ref.watch(dayOffsetProvider);
    final me = primaryProfile(ref.watch(profilesProvider).value ?? const []);
    if (me == null || !me.timeKnown) return const SizedBox.shrink();
    return Material(
      color: Night.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Night.line)),
      child: InkWell(
        key: const ValueKey('planets-entry'),
        borderRadius: BorderRadius.circular(20),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlanetStoryPage())),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            SizedBox(
              width: 92,
              height: 34,
              child: Stack(children: [
                for (final (i, p) in ['Saturn', 'Jupiter', 'Venus', 'Mars', 'Mercury'].indexed) Positioned(left: i * 14.0, child: PlanetIcon(p, size: 34)),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(offset == 0 ? s.planetsToday : s.planetsTomorrow, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
            const Icon(Icons.chevron_right_rounded, color: Night.muted),
          ]),
        ),
      ),
    );
  }
}

/// The written paragraph for the day. The server builds it the first time and keeps it, so it does not change.
class _HoroscopeText extends ConsumerWidget {
  const _HoroscopeText();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final offset = ref.watch(dayOffsetProvider);
    final text = ref.watch(dailyTextProvider);
    return Container(
      key: const ValueKey('daily-text'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: Night.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(offset == 0 ? s.horoscopeToday : s.horoscopeTomorrow, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        text.when(
          loading: () => _Building(label: offset == 0 ? s.buildingToday : s.buildingTomorrow),
          error: (e, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.loadError, key: const ValueKey('daily-text-error'), style: const TextStyle(color: Night.muted, height: 1.5)),
            TextButton(key: const ValueKey('daily-text-retry'), onPressed: () => ref.invalidate(dailyTextProvider), child: Text(s.retry)),
          ]),
          data: (t) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t?.text ?? '', key: const ValueKey('daily-text-body'), style: const TextStyle(fontSize: 14, height: 1.6, color: Night.muted)),
            if (t != null && t.locked) const _ReadFullLock(),
          ]),
        ),
      ]),
    );
  }
}

/// Under a free account's opening of the horoscope: the rest, blurred, with a lock that opens Premium.
class _ReadFullLock extends ConsumerWidget {
  const _ReadFullLock();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    Widget bar(double widthFactor) => FractionallySizedBox(
          widthFactor: widthFactor,
          child: Container(height: 10, margin: const EdgeInsets.only(bottom: 9), decoration: BoxDecoration(color: Colors.white.withValues(alpha: .28), borderRadius: BorderRadius.circular(5))),
        );
    return InkWell(
      key: const ValueKey('daily-text-premium'),
      borderRadius: BorderRadius.circular(14),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PaywallPage())),
      child: Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Column(children: [
          Stack(alignment: Alignment.center, children: [
            ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4), child: Column(children: [bar(1), bar(.92), bar(.55)])),
            const Icon(Icons.lock_rounded, size: 30, color: Night.gold),
          ]),
          const SizedBox(height: 4),
          Text(s.readFull, key: const ValueKey('daily-text-locked'), textAlign: TextAlign.center, style: const TextStyle(color: Night.gold, fontWeight: FontWeight.w700, fontSize: 13.5)),
        ]),
      ),
    );
  }
}

/// Shown while the server writes the day's horoscope (the first open of the day can take half a minute).
class _Building extends StatefulWidget {
  const _Building({required this.label});
  final String label;
  @override
  State<_Building> createState() => _BuildingState();
}

class _BuildingState extends State<_Building> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const ValueKey('daily-text-building'),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(children: [
        SizedBox(
          height: 46,
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              // Three stars light up one after the other, then start again.
              Widget star(double phase, double size) {
                final v = ((_c.value - phase) % 1.0);
                final glow = v < .35 ? (1 - (v / .35 - .5).abs() * 2).clamp(0.0, 1.0) : 0.0;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  child: Opacity(opacity: .25 + .75 * glow, child: Transform.scale(scale: .8 + .35 * glow, child: Icon(Icons.auto_awesome, size: size, color: const Color(0xFFB9ADFF)))),
                );
              }

              return Row(mainAxisAlignment: MainAxisAlignment.center, children: [star(0, 20), star(.2, 28), star(.4, 20)]);
            },
          ),
        ),
        const SizedBox(height: 6),
        Text(widget.label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.5, color: Night.muted)),
      ]),
    );
  }
}

class _CityChip extends StatelessWidget {
  const _CityChip({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const ValueKey('city-chip'),
      borderRadius: BorderRadius.circular(99),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: Night.surfaceRaised, borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.place_outlined, size: 14, color: Night.cyan),
          const SizedBox(width: 4),
          Flexible(child: Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
          const Icon(Icons.expand_more_rounded, size: 16, color: Night.muted),
        ]),
      ),
    );
  }
}

/// Signed in with consent but no birth details yet: invite them to add them for a personal card.
class _AddBirthBanner extends ConsumerWidget {
  const _AddBirthBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    if (!auth.signedIn || !auth.user!.consented) return const SizedBox.shrink();
    final s = ref.watch(settingsProvider).s;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: InkWell(
        key: const ValueKey('add-birth-banner'),
        borderRadius: BorderRadius.circular(20),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BirthDetailsPage())),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Night.violet.withValues(alpha: .6)),
            color: Night.surface,
          ),
          child: Row(children: [
            const Icon(Icons.auto_awesome_rounded, color: Night.violet),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.addBirth, style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(s.addBirthBody, style: const TextStyle(color: Night.muted, fontSize: 12.5, height: 1.4)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: Night.muted),
          ]),
        ),
      ),
    );
  }
}
