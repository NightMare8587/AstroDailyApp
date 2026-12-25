import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/reminders/local_reminders.dart';
import '../../core/state/providers.dart';
import '../../core/state/sky.dart';
import '../../core/theme/tokens.dart';
import '../sky/sky_art.dart';
import '../sky/sky_page.dart';
import 'today_style.dart';
import 'window_clock.dart' show nowProvider;

/// The way into the sky ahead: the next event as a teaser, with a "Remind me" for it. Not offered until the sky has
/// loaded something to show.
class SkyEntry extends ConsumerWidget {
  const SkyEntry({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final lang = ref.watch(settingsProvider).lang;
    final next = ref.watch(skyEventsProvider).value?.events.firstOrNull;
    if (next == null) return const SizedBox.shrink();
    final clock = ref.watch(nowProvider)();
    final when = next.when.toLocal();
    final today = DateTime(clock.year, clock.month, clock.day);
    final days = DateTime(
      when.year,
      when.month,
      when.day,
    ).difference(today).inDays;
    final label =
        days <= 0 ? s.today : (days == 1 ? s.tomorrow : s.skyDays(days));

    // The reminder comes at 8 in the morning of the day itself; if that has passed, half an hour before the moment.
    var at = DateTime(when.year, when.month, when.day, 8);
    if (!at.isAfter(clock)) at = when.subtract(const Duration(minutes: 30));
    final canRemind = at.isAfter(clock);
    final id = 9000000 + (when.millisecondsSinceEpoch ~/ 86400000) % 100000;
    final isSet = (ref.watch(reminderBookProvider)[id] ?? 0) >
        clock.millisecondsSinceEpoch;

    return TodayCard(
      key: const ValueKey('sky-entry'),
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const SkyPage())),
      child: Row(
        children: [
          SkyGlyph(next, size: 40),
          const SizedBox(width: Gap.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.skyAhead, style: TodayType.title),
                const SizedBox(height: 2),
                Text(
                  '${next.title(lang)} · $label',
                  maxLines: 2,
                  style: TodayType.caption,
                ),
              ],
            ),
          ),
          if (canRemind) ...[
            const SizedBox(width: Gap.s),
            Material(
              color: Night.surfaceRaised,
              borderRadius: BorderRadius.circular(99),
              child: InkWell(
                key: const ValueKey('sky-remind'),
                borderRadius: BorderRadius.circular(99),
                onTap: isSet
                    ? null
                    : () async {
                        final ok =
                            await ref.read(reminderBookProvider.notifier).set(
                                  id: id,
                                  at: at,
                                  title: s.skySoonTitle(next.title(lang)),
                                  kind: 'sky',
                                  titleEn: next.titleEn,
                                  titleHi: next.titleHi,
                                );
                        if (!ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(s.reminderNeedsAllow)),
                          );
                        }
                      },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Text(
                    isSet ? s.reminderSet : s.remindMe,
                    style: TodayType.caption.copyWith(
                      fontWeight: FontWeight.w700,
                      color: isSet ? Night.teal : Night.text,
                    ),
                  ),
                ),
              ),
            ),
          ] else
            const Icon(Icons.chevron_right_rounded, color: Night.muted),
        ],
      ),
    );
  }
}
