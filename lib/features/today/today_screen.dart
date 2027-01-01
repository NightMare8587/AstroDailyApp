import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/chat.dart';
import '../../core/api/models.dart';
import '../../core/i18n/friendly_date.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/auth.dart';
import '../../core/state/billing.dart' show isPremiumProvider;
import '../../core/state/phone_country.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../../preview/flags.dart';
import '../ask/ask_screen.dart';
import '../auth/birth_details_page.dart';
import '../me/city_picker.dart';
import '../me/moon_sign_picker.dart';
import 'horoscope_card.dart';
import 'locked_day.dart';
import 'planets_entry.dart';
import 'sky_entry.dart';
import 'today_body.dart';
import 'today_header.dart';
import 'today_style.dart';
import 'widgets.dart';
import 'window_clock.dart';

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

    // Not a card for New Delhi first and the question after it. Only the first time: reading the country again when the
    // app comes back must not take the page away.
    if (settings.homePlace == null && !ref.watch(phoneCountryProvider.select((c) => c.hasValue))) {
      return const SafeArea(child: Center(child: CircularProgressIndicator()));
    }
    if (ref.watch(needsCityProvider)) {
      // The city is needed (sunrise, sunset and the good and avoid times come from it), so there is no way to skip it.
      return SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                  child: CityPicker(
                    onPicked: (p) =>
                        ref.read(settingsProvider.notifier).setHomePlace(p),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final card = ref.watch(cardProvider);
    final offset = ref.watch(dayOffsetProvider);
    final personal = mode == TodayMode.personal;
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async => ref.refresh(cardProvider.future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Gap.m, 12, Gap.m, Gap.l),
          children: [
            TodayHeader(personal: personal),
            SizedBox(height: previewBuild26 ? 10 : Gap.m),
            DayStrip(personal: personal),
            SizedBox(height: previewBuild26 && ref.watch(isPremiumProvider) == false ? 12 : Gap.l),
            if (mode == TodayMode.rashi) const _AddBirthBanner(),
            if (personal &&
                offset >= 2 &&
                ref.watch(isPremiumProvider) == false)
              LockedDay(
                date: DateTime.now().add(Duration(days: offset)),
                lang: settings.lang,
              )
            else
              card.when(
                loading: () => const Padding(
                  padding: EdgeInsets.only(top: 120),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => _ErrorBox(
                  message: s.loadError,
                  retry: s.retry,
                  onRetry: () => ref.invalidate(cardProvider),
                ),
                data: (c) => c == null
                    ? const SizedBox.shrink()
                    : TodayBody(
                        card: c,
                        lang: settings.lang,
                        personal: personal,
                        offset: offset,
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({
    required this.message,
    required this.retry,
    required this.onRetry,
  });
  final String message;
  final String retry;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 60),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Night.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Night.line),
      ),
      child: Column(
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 14),
          FilledButton(onPressed: onRetry, child: Text(retry)),
        ],
      ),
    );
  }
}

/// The day's card: score, areas, times, suggestions and panchang. The Calendar opens the same body for any day.
class DayCardBody extends ConsumerWidget {
  const DayCardBody({
    super.key,
    required this.card,
    required this.lang,
    required this.cityLabel,
    this.personal = false,
    this.showHoroscopeText = true,
  });
  final DayCard card;
  final String lang;
  final String cityLabel;
  final bool personal;
  final bool
  showHoroscopeText; // the written paragraph is only for today and tomorrow

  String _dateLine() {
    final d = DateTime.tryParse(card.date);
    if (d == null) return card.date;
    try {
      return DateFormat(
        lang == 'hi' ? 'EEEE, d MMMM' : 'EEEE, d MMM',
        lang == 'hi' ? 'hi' : 'en',
      ).format(d);
    } catch (_) {
      return card
          .date; // locale data missing: show the plain date rather than break the card
    }
  }

  /// What the guide is told about this day: its date, score and the area scores. The day's own good-time facts are in the guide's own context.
  AskTopic _askTopic(Strings s) => AskTopic(
    source: showHoroscopeText ? 'today' : 'calendar',
    label: friendlyDate(card.date, s.lang),
    note:
        'Day score ${card.score} out of 5. Areas: ${card.areas.map((a) => '${a.name.of('en')} ${a.score}').join(', ')}.',
    starters: s.askStarters(showHoroscopeText ? 'today' : 'calendar'),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings(lang);
    final sign = card.rashiName?.of(lang) ?? '';
    // The same one as "Best time today": for today the next that has not ended, for another date its first.
    final date = DateTime.tryParse(card.date);
    final now = ref.watch(nowProvider)();
    final best = date == null ? card.best.firstOrNull : bestTimeAt(card.best, date, DateUtils.isSameDay(date, now) ? now : date);
    final avoid = card.rahuKaal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _dateLine(),
                    style: const TextStyle(color: Night.muted, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    sign.isEmpty ? s.yourDay : sign,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (personal)
                    Text(
                      s.personalCard.toUpperCase(),
                      key: const ValueKey('personal-tag'),
                      style: const TextStyle(
                        color: Night.cyan,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                  const SizedBox(height: 6),
                  _CityChip(
                    label: cityLabel,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const CityPickerPage()),
                    ),
                  ),
                ],
              ),
            ),
            ScoreRing(score: card.score, label: s.outOf5),
          ],
        ),
        const SizedBox(height: 18),
        AreaBars(areas: card.areas, lang: lang),
        // The good time and the go-easy time matter most, so they come straight after the scores.
        if (best != null || avoid != null) ...[
          const SizedBox(height: 18),
          Row(
            children: [
              if (best != null)
                Expanded(
                  child: TimeTile(
                    caption: s.goodTime,
                    window: best,
                    color: Night.teal,
                    s: s,
                    date: card.date,
                  ),
                ),
              if (best != null && avoid != null) const SizedBox(width: 10),
              if (avoid != null)
                Expanded(
                  child: TimeTile(
                    caption: s.goEasyTime,
                    window: avoid,
                    color: Night.rose,
                    s: s,
                    date: card.date,
                  ),
                ),
            ],
          ),
        ],
        if (personal) ...[
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: AskAboutButton(topic: _askTopic(s)),
          ),
        ],
        if (personal && showHoroscopeText) ...[
          const SizedBox(height: 14),
          const HoroscopeCard(),
          const SizedBox(height: 12),
          const PlanetsEntry(),
        ],
        const SizedBox(height: 14),
        SuggestionCard(title: s.suitsToday, color: Night.teal, items: card.dos),
        const SizedBox(height: 12),
        SuggestionCard(title: s.goEasyOn, color: Night.gold, items: card.donts),
        const SizedBox(height: 12),
        PanchangRow(p: card.panchang, s: s),
        if (personal) ...[const SizedBox(height: 12), const SkyEntry()],
        const SizedBox(height: 16),
        if (lang == 'hi' && !card.translated)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              s.englishWording,
              style: const TextStyle(color: Night.muted, fontSize: 11.5),
            ),
          ),
        Text(
          card.disclaimer.of(lang),
          style: const TextStyle(
            color: Night.muted,
            fontSize: 11.5,
            height: 1.5,
          ),
        ),
      ],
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
        decoration: BoxDecoration(
          color: Night.surfaceRaised,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.place_outlined, size: 14, color: Night.cyan),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(Icons.expand_more_rounded, size: 16, color: Night.muted),
          ],
        ),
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
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const BirthDetailsPage())),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Night.violet.withValues(alpha: .6)),
            color: Night.surface,
          ),
          child: Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, color: Night.violet),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.addBirth,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.addBirthBody,
                      style: const TextStyle(
                        color: Night.muted,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Night.muted),
            ],
          ),
        ),
      ),
    );
  }
}
