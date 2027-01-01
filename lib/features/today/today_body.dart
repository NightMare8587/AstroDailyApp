import 'package:flutter/material.dart';

import '../../core/api/models.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';
import '../../preview/flags.dart';
import '../sky/solar_entry.dart';
import '../worship/worship_page.dart';
import 'area_tiles.dart';
import 'for_you_line.dart';
import 'best_time_card.dart';
import 'explore_grid.dart';
import 'for_today_row.dart';
import 'horoscope_card.dart';
import 'planets_entry.dart';
import 'sky_entry.dart';
import 'suggestion_pair.dart';
import 'today_hero.dart';
import 'today_style.dart';

/// The Today tab's content, in the order that answers the person's questions: how is my day, which areas, what to do and
/// not do, when is the good time, then the longer reading and the rest. Calendar days keep the older [DayCardBody].
class TodayBody extends StatelessWidget {
  const TodayBody({
    super.key,
    required this.card,
    required this.lang,
    required this.personal,
    required this.offset,
  });
  final DayCard card;
  final String lang;
  final bool personal;
  final int offset; // 0 = today, 1 = tomorrow

  @override
  Widget build(BuildContext context) {
    final s = Strings(lang);
    final p = card.panchang;
    // Preview only: tighter on a free person's Today, so the locked best time is on the first screen.
    final gap = previewBuild26 && card.windowsLocked ? 12.0 : Gap.l;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TodayHero(card: card, lang: lang, personal: personal),
        SizedBox(height: gap),
        // Preview: the person's own line sits directly under the day message, outside the locked card.
        if (previewBuild26 && card.windowsLocked && card.forYou != null) ...[
          ForYouLine(line: card.forYou!, s: s),
          SizedBox(height: gap),
        ],
        AreaTiles(card: card),
        SizedBox(height: gap),
        if (offset == 0 && card.dailyCards.isNotEmpty) ...[
          ForTodayRow(cards: card.dailyCards, lang: lang),
          SizedBox(height: gap),
        ],
        if (previewBuild26 && card.windowsLocked) ...[
          BestTimeCard(card: card, offset: offset),
          SizedBox(height: gap),
        ],
        if (offset == 0) ...[
          const ExploreGrid(),
          const SizedBox(height: Gap.l),
          const SolarHomeCard(),
          const SizedBox(height: Gap.l),
        ],
        SuggestionPair(card: card, lang: lang),
        const SizedBox(height: Gap.l),
        if (!(previewBuild26 && card.windowsLocked)) BestTimeCard(card: card, offset: offset),
        if (personal && offset < 2) ...[
          // the written paragraph, planets and sky are for today and tomorrow
          const SizedBox(height: Gap.m),
          const HoroscopeCard(),
          const SizedBox(height: Gap.m),
          const PlanetsEntry(),
          const SizedBox(height: Gap.m),
          const SkyEntry(),
        ],
        if (offset == 0) ...[
          const SizedBox(height: Gap.m),
          const WorshipCard(),
        ],
        const SizedBox(height: Gap.l),
        Text(
          '${s.tithi} ${p.tithi.of(lang)} · ${s.nakshatra} ${p.nakshatra.of(lang)} · ${s.yoga} ${p.yoga.of(lang)}',
          key: const ValueKey('panchang-line'),
          textAlign: TextAlign.center,
          style: TodayType.caption,
        ),
        const SizedBox(height: Gap.s),
        if (lang == 'hi' && !card.translated)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              s.englishWording,
              textAlign: TextAlign.center,
              style: TodayType.caption,
            ),
          ),
        Text(
          card.disclaimer.of(lang),
          textAlign: TextAlign.center,
          style: TodayType.caption.copyWith(color: Night.muted),
        ),
      ],
    );
  }
}
