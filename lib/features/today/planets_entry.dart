import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../feature_open.dart';
import '../../core/state/auth.dart' show profilesProvider;
import '../../core/state/chart.dart' show primaryProfile;
import '../../core/state/providers.dart';
import '../../core/theme/planet_icon.dart';
import '../../core/theme/tokens.dart';
import 'planet_story_page.dart';
import 'today_style.dart';

/// The way into the day's swipeable planet cards, with the planets' own pictures. Only with a birth time and city:
/// the planets' houses need them.
class PlanetsEntry extends ConsumerWidget {
  const PlanetsEntry({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final offset = ref.watch(dayOffsetProvider);
    final me = primaryProfile(ref.watch(profilesProvider).value ?? const []);
    if (me == null || !me.exact) return const SizedBox.shrink();
    return TodayCard(
      key: const ValueKey('planets-entry'),
      onTap: () => openFeature(context, 'planet_story', (_) => const PlanetStoryPage()),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            height: 40,
            child: Stack(
              children: [
                for (final (i, p) in [
                  'Saturn',
                  'Jupiter',
                  'Venus',
                  'Mars',
                  'Mercury',
                ].indexed)
                  Positioned(left: i * 14.0, child: PlanetIcon(p, size: 40)),
              ],
            ),
          ),
          const SizedBox(width: Gap.m),
          Expanded(
            child: Text(
              offset == 0 ? s.planetsToday : s.planetsTomorrow,
              style: TodayType.title,
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: Night.muted),
        ],
      ),
    );
  }
}
