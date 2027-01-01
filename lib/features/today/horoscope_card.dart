import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart' show DailyText;
import '../../core/state/providers.dart';
import '../../core/i18n/open_start_strings.dart';
import '../../core/theme/tokens.dart';
import '../premium/paywall_page.dart';
import '../premium/premium_button.dart';
import 'today_style.dart';

/// The written paragraph for the day. The server builds it the first time and keeps it, so it does not change. A free
/// account reads the opening, then one glowing button: the only one on the page.
class HoroscopeCard extends ConsumerWidget {
  const HoroscopeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final offset = ref.watch(dayOffsetProvider);
    final text = ref.watch(dailyTextProvider);
    return TodayCard(
      key: const ValueKey('daily-text'),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              offset == 0 ? s.horoscopeToday : s.horoscopeTomorrow,
              style: TodayType.title,
            ),
            const SizedBox(height: Gap.s),
            text.when(
              loading: () => _Building(
                label: offset == 0 ? s.buildingToday : s.buildingTomorrow,
              ),
              error: (e, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.loadError,
                    key: const ValueKey('daily-text-error'),
                    style: TodayType.body,
                  ),
                  TextButton(
                    key: const ValueKey('daily-text-retry'),
                    onPressed: () => ref.invalidate(dailyTextProvider),
                    child: Text(s.retry),
                  ),
                ],
              ),
              data: (t) => _Body(t: t, readFull: s.horoscopeHint, tomorrow: offset != 0),
            ),
          ],
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.t, required this.readFull, required this.tomorrow});
  final bool tomorrow;
  final DailyText? t;
  final String readFull;

  @override
  Widget build(BuildContext context) {
    Widget bar(double f) => FractionallySizedBox(
      widthFactor: f,
      child: Container(
        height: 10,
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .18),
          borderRadius: BorderRadius.circular(5),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t?.text ?? '',
          key: const ValueKey('daily-text-body'),
          style: TodayType.body,
        ),
        if (t != null && t!.locked) ...[
          const SizedBox(height: Gap.m),
          // The rest of the reading, as faded lines: there is more, and this is how to get it.
          Opacity(
            opacity: .7,
            child: Column(children: [bar(1), bar(.92), bar(.55)]),
          ),
          const SizedBox(height: Gap.s),
          KeyedSubtree(
            key: const ValueKey('daily-text-premium'),
            child: PremiumButton(
              label: readFull,
              onTap: () => PaywallPage.openLocked(context, 'horoscope', source: tomorrow ? 'horoscope_tomorrow' : 'horoscope'),
            ),
          ),
        ],
      ],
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

class _BuildingState extends State<_Building>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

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
      child: Column(
        children: [
          SizedBox(
            height: 46,
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) {
                // Three stars light up one after the other, then start again.
                Widget star(double phase, double size) {
                  final v = ((_c.value - phase) % 1.0);
                  final glow = v < .35
                      ? (1 - (v / .35 - .5).abs() * 2).clamp(0.0, 1.0)
                      : 0.0;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    child: Opacity(
                      opacity: .25 + .75 * glow,
                      child: Transform.scale(
                        scale: .8 + .35 * glow,
                        child: Icon(
                          Icons.auto_awesome,
                          size: size,
                          color: Night.violet,
                        ),
                      ),
                    ),
                  );
                }

                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [star(0, 20), star(.2, 28), star(.4, 20)],
                );
              },
            ),
          ),
          const SizedBox(height: 6),
          Text(
            widget.label,
            textAlign: TextAlign.center,
            style: TodayType.body,
          ),
        ],
      ),
    );
  }
}
