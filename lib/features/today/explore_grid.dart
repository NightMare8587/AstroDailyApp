import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/fasts.dart';
import '../../core/discovery/discovery_rules.dart';
import '../../core/discovery/discovery_service.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../discovery/open_discovery_feature.dart';
import 'today_style.dart';
import 'window_clock.dart' show nowProvider;

/// "Coming up for you": 2x3 feature grid shown on Today above the 3D sky card.
class ExploreGrid extends ConsumerWidget {
  const ExploreGrid({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final lang = settings.lang;
    final fasts = ref.watch(discoveryFastsProvider).value;
    final now = ref.watch(nowProvider)();
    final today = DateTime(now.year, now.month, now.day);

    FastDay? nextFast;
    if (fasts != null) {
      for (final f in fasts.fasts) {
        final d = DateTime(f.date.year, f.date.month, f.date.day);
        if (d.isBefore(today)) continue;
        if (nextFast == null || d.isBefore(nextFast.date)) nextFast = f;
      }
    }

    final tiles = [
      (
        key: 'fasts',
        feature: DiscoveryFeature.fasts,
        color: Night.gold,
        title: nextFast != null ? nextFast.name.of(lang) : s.exploreFastFallbackTitle,
        subtitle: nextFast != null ? formatDiscoveryDate(nextFast.date, lang) : s.exploreFastFallbackSub,
      ),
      (
        key: 'week',
        feature: DiscoveryFeature.week,
        color: const Color(0xFF6FA8FF),
        title: s.exploreWeekTitle,
        subtitle: s.exploreWeekSub,
      ),
      (
        key: 'muhurta',
        feature: DiscoveryFeature.muhurta,
        color: Night.teal,
        title: s.exploreMuhurtaTitle,
        subtitle: s.exploreMuhurtaSub,
      ),
      (
        key: 'date_check',
        feature: DiscoveryFeature.dateCheck,
        color: Night.violet,
        title: s.exploreDateCheckTitle,
        subtitle: s.exploreDateCheckSub,
      ),
      (
        key: 'match',
        feature: DiscoveryFeature.match,
        color: Night.rose,
        title: s.exploreMatchTitle,
        subtitle: s.exploreMatchSub,
      ),
      (
        key: 'yogas',
        feature: DiscoveryFeature.yogas,
        color: Night.cyan,
        title: s.exploreYogasTitle,
        subtitle: s.exploreYogasSub,
      ),
    ];

    Widget tileWidget(({String key, String feature, Color color, String title, String subtitle}) item) =>
        Expanded(
          child: Material(
            color: Night.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Night.line),
            ),
            child: InkWell(
              key: ValueKey('explore-tile-${item.key}'),
              borderRadius: BorderRadius.circular(16),
              onTap: () => openDiscoveredFeature(
                context,
                ref,
                item.feature,
                source: 'explore',
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                child: Row(
                  children: [
                    Container(
                      width: 3.5,
                      height: 32,
                      decoration: BoxDecoration(
                        color: item.color,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Night.text,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Night.muted,
                              height: 1.25,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

    return Column(
      key: const ValueKey('explore-section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(s.exploreTitle, style: TodayType.title),
        const SizedBox(height: Gap.s),
        for (var row = 0; row < 3; row++) ...[
          if (row > 0) const SizedBox(height: Gap.s),
          Row(
            children: [
              tileWidget(tiles[row * 2]),
              const SizedBox(width: Gap.s),
              tileWidget(tiles[row * 2 + 1]),
            ],
          ),
        ],
      ],
    );
  }
}
