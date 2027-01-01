import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/chat.dart';
import '../../core/api/models.dart';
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

/// The five life areas as five equal tiles, each with a bar in its own colour along the bottom.
class AreaTiles extends ConsumerWidget {
  const AreaTiles({super.key, required this.card});
  final DayCard card;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final free = ref.watch(isPremiumProvider) == false;
    final large = MediaQuery.textScalerOf(context).scale(12) > 18;
    final tiles = [
      for (final a in card.areas)
        _Tile(
          key: ValueKey('area-tile-${a.key}'),
          area: a,
          s: settings.s,
          locked: free && !_openAreas.contains(a.key),
          card: card,
          large: large,
        ),
    ];
    if (large) {
      return LayoutBuilder(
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
      );
    }
    return Row(
      children: [
        for (final (i, tile) in tiles.indexed) ...[
          if (i > 0) const SizedBox(width: Gap.s),
          Expanded(child: tile),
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
    required this.card,
    this.large = false,
  });
  final Area area;
  final Strings s;
  final bool locked;
  final DayCard card;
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
    return Material(
      color: Night.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          if (locked) {
            final source = switch (area.key) {
              'career' => 'area_career',
              'money' => 'area_money',
              'relationships' => 'area_relationships',
              'health' => 'area_health',
              'mind' => 'area_mind',
              _ => 'area',
            };
            PaywallPage.openLocked(context, 'area', source: source);
          } else {
            showModalBottomSheet<void>(
              context: context,
              backgroundColor: Night.dusk,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              builder: (_) => _AreaSheet(area: area, s: s, card: card),
            );
          }
        },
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
