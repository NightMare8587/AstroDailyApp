import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/chat.dart';
import '../../core/api/models.dart';
import '../../core/i18n/area_lines.dart';
import '../../core/i18n/friendly_date.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/auth.dart';
import '../../core/state/billing.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../ask/open_dhruv.dart';
import '../premium/paywall_page.dart';
import 'today_style.dart';

/// Career and Money are open for everyone. The other areas are for Premium: a free account sees a lock, and a tap on it
/// opens Premium. Nothing is locked until the server has said the account is free.
const _openAreas = {'career', 'money'};

/// The five life areas as five small tiles in a row, and under them one line for the area picked (Career at first). A
/// tap on another open tile moves the line to it; a tap on the picked one opens its score and the way into the chat.
class AreaTiles extends ConsumerStatefulWidget {
  const AreaTiles({super.key, required this.card, this.offset = 0});
  final DayCard card;
  final int offset; // 0 = today: the lines speak of "today", so no other day has one

  @override
  ConsumerState<AreaTiles> createState() => _AreaTilesState();
}

class _AreaTilesState extends ConsumerState<AreaTiles> {
  String _picked = 'career';

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final settings = ref.watch(settingsProvider);
    final free = ref.watch(isPremiumProvider) == false;
    final large = MediaQuery.textScalerOf(context).scale(12) > 18;
    bool locked(Area a) => free && !_openAreas.contains(a.key);
    final picked = card.areas.where((a) => a.key == _picked && !locked(a)).firstOrNull ??
        card.areas.where((a) => !locked(a)).firstOrNull;
    final line = widget.offset != 0 || picked == null
        ? null
        : areaLine(area: picked.key, score: picked.score, date: card.date, lang: settings.lang);
    final tiles = [
      for (final a in card.areas)
        _Tile(
          key: ValueKey('area-tile-${a.key}'),
          area: a,
          s: settings.s,
          locked: locked(a),
          selected: line != null && a.key == picked?.key,
          large: large,
          onTap: () {
            if (locked(a)) {
              final source = switch (a.key) {
                'career' => 'area_career',
                'money' => 'area_money',
                'relationships' => 'area_relationships',
                'health' => 'area_health',
                'mind' => 'area_mind',
                _ => 'area',
              };
              // A date marks a day other than today: the paywall's question is about today only.
              PaywallPage.openLocked(context, 'area',
                  source: source, date: widget.offset == 0 ? null : DateTime.tryParse(card.date));
            } else if (line != null && a.key != picked?.key) {
              setState(() => _picked = a.key);
            } else {
              showModalBottomSheet<void>(
                context: context,
                backgroundColor: Night.dusk,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                builder: (_) => _AreaSheet(area: a, s: settings.s, card: card),
              );
            }
          },
        ),
    ];
    final row = large
        ? LayoutBuilder(
            builder: (context, box) {
              final width = (box.maxWidth - Gap.s) / 2;
              return Wrap(
                spacing: Gap.s,
                runSpacing: Gap.s,
                children: [
                  for (final tile in tiles) SizedBox(width: width, child: tile),
                ],
              );
            },
          )
        : Row(
            children: [
              for (final (i, tile) in tiles.indexed) ...[
                if (i > 0) const SizedBox(width: Gap.s),
                Expanded(child: tile),
              ],
            ],
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        if (line != null) ...[
          const SizedBox(height: Gap.s),
          Text(line, key: const ValueKey('area-line'), style: TodayType.body.copyWith(color: Night.text)),
        ],
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.area,
    required this.s,
    required this.locked,
    required this.selected,
    required this.onTap,
    this.large = false,
  });
  final Area area;
  final Strings s;
  final bool locked;
  final bool selected; // the line under the row is this area's
  final VoidCallback onTap;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final color = Night.areaColor(area.key);
    final scale = MediaQuery.textScalerOf(context);
    final height = large
        ? math.max(
            64.0,
            20 + scale.scale(12) * 1.35 * 2 + scale.scale(16) * 1.6,
          )
        : math.max(64.0, 20 + scale.scale(12) + scale.scale(16) * 1.6);
    return Semantics(
      selected: selected,
      child: Material(
      color: selected ? Night.surfaceRaised : Night.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: height,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: large
                        ? Text(
                            s.areaShort(area.key, area.name.of(s.lang)),
                            textAlign: TextAlign.center,
                            style: TodayType.caption,
                          )
                        : FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              s.areaShort(area.key, area.name.of(s.lang)),
                              style: TodayType.caption,
                            ),
                          ),
                  ),
                  const SizedBox(height: 2),
                  locked
                      ? const Icon(
                          Icons.lock_outline_rounded,
                          size: 12,
                          color: Night.muted,
                        )
                      : Text('${area.score}', style: TodayType.title),
                ],
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  height: 4,
                  color: color.withValues(alpha: locked ? .35 : 1),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}

/// A short sheet for an open area: its score, what the score means, and a way into the chat about it.
class _AreaSheet extends ConsumerWidget {
  const _AreaSheet({required this.area, required this.s, required this.card});
  final Area area;
  final Strings s;
  final DayCard card;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = area.name.of(s.lang);
    final band = area.score >= 4
        ? s.goodDay
        : (area.score <= 2 ? s.easyDay : s.steadyDay);
    final signedIn = ref.watch(authProvider.select((a) => a.signedIn));
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.m, Gap.m, Gap.m, Gap.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .25),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: Gap.l),
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: Night.areaColor(area.key),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: Gap.s),
                Expanded(child: Text(name, style: TodayType.title)),
              ],
            ),
            const SizedBox(height: Gap.m),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${area.score}', style: TodayType.hero),
                const SizedBox(width: Gap.s),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('/ 5 · $band', style: TodayType.body),
                ),
              ],
            ),
            if (signedIn) ...[
              const SizedBox(height: Gap.l),
              FilledButton.icon(
                key: const ValueKey('area-sheet-ask'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: const StadiumBorder(),
                ),
                onPressed: () => openDhruvTopic(
                  context,
                  AskTopic(
                    source: 'today',
                    label: '${friendlyDate(card.date, s.lang)} ${area.name.of(s.lang)}',
                    note: '${area.name.of(s.lang)} scores ${area.score} out of 5 today. Day score ${card.score} out of 5.',
                    starters: s.askStarters('today'),
                  ),
                ),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                label: Text(s.askAboutArea(name)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
