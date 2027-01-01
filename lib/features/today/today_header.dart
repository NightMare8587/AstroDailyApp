import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../feature_open.dart';
import '../../core/state/auth.dart';
import '../../core/state/billing.dart' show isPremiumProvider;
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../calendar/calendar_page.dart';
import '../inbox/inbox_page.dart';
import '../me/city_picker.dart';
import 'today_style.dart';

String _fmt(DateTime d, String lang, String pattern) {
  try {
    return DateFormat(pattern, lang == 'hi' ? 'hi' : 'en').format(d);
  } catch (_) {
    return '${d.day}/${d.month}'; // locale data missing: a plain date rather than a broken header
  }
}

/// The date and city on the left, the bell on the right. Nothing else: the days are the strip below.
class TodayHeader extends ConsumerWidget {
  const TodayHeader({super.key, required this.personal});
  final bool personal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final offset = ref.watch(dayOffsetProvider);
    final date = DateTime.now().add(Duration(days: offset));
    final unread = ref.watch(inboxProvider).value?.unread ?? 0;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                key: personal
                    ? const ValueKey('open-calendar')
                    : null, // only someone with a chart has a calendar
                onTap: personal
                    ? () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const CalendarPage()),
                      )
                    : null,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        _fmt(date, settings.lang, 'EEE, d MMM'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TodayType.title,
                      ),
                    ),
                    if (personal)
                      const Icon(
                        Icons.expand_more_rounded,
                        size: 20,
                        color: Night.muted,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 2),
              InkWell(
                key: const ValueKey('city-chip'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const CityPickerPage()),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.place_outlined,
                      size: 14,
                      color: Night.cyan,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        homeCityLabel(ref),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TodayType.caption,
                      ),
                    ),
                    const Icon(
                      Icons.expand_more_rounded,
                      size: 14,
                      color: Night.muted,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (ref.watch(authProvider).user != null)
          Material(
            color: Night.surface,
            shape: const CircleBorder(),
            child: IconButton(
              key: const ValueKey('open-inbox'),
              tooltip: s.notifications,
              onPressed: () async {
                await openFeature(context, 'inbox', (_) => const InboxPage());
                ref.invalidate(
                  inboxProvider,
                ); // the dot is gone once they were read
              },
              icon: Badge(
                isLabelVisible: unread > 0,
                smallSize: 8,
                backgroundColor: Night.cyan,
                child: const Icon(
                  Icons.notifications_none_rounded,
                  color: Night.muted,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Five equal day tiles. Each switches the screen in place; the days after tomorrow are Premium and show a lock.
class DayStrip extends ConsumerWidget {
  const DayStrip({super.key, required this.personal});
  final bool personal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final offset = ref.watch(dayOffsetProvider);
    final now = DateTime.now();
    final scaler = MediaQuery.textScalerOf(context);
    final large = scaler.scale(12) > 18;
    Widget tile(int i, {required bool large}) => _DayTile(
      key: ValueKey('day-tile-$i'),
      caption: i == 0
          ? s.today
          : _fmt(now.add(Duration(days: i)), settings.lang, 'EEE'),
      number: '${now.add(Duration(days: i)).day}',
      on: offset == i,
      locked: i >= 2 && ref.watch(isPremiumProvider) == false,
      large: large,
      onTap: () {
        if (offset != i && (i < 2 || ref.read(isPremiumProvider) != false)) {
          recordFeatureOpen(context, 'day');
        }
        ref.read(dayOffsetProvider.notifier).set(i);
      },
    );
    if (large) {
      final cellWidth = math.max(56.0, scaler.scale(12) * 6 + 16);
      return SingleChildScrollView(
        key: const ValueKey('day-strip-scroll'),
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < 5; i++) ...[
              if (i > 0) const SizedBox(width: Gap.s),
              SizedBox(
                width: cellWidth,
                child: (personal || i < 2)
                    ? tile(i, large: true)
                    : const SizedBox(height: 56),
              ),
            ],
          ],
        ),
      );
    }
    return Row(
      children: [
        for (var i = 0; i < 5; i++) ...[
          if (i > 0) const SizedBox(width: Gap.s),
          Expanded(
            child: (personal || i < 2)
                ? tile(i, large: false)
                : const SizedBox(height: 56),
          ),
        ],
      ],
    );
  }
}

class _DayTile extends StatelessWidget {
  const _DayTile({
    super.key,
    required this.caption,
    required this.number,
    required this.on,
    required this.onTap,
    this.locked = false,
    this.large = false,
  });
  final String caption;
  final String number;
  final bool on;
  final VoidCallback onTap;
  final bool locked; // Premium day: a small lock beside the number
  final bool large;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context);
    final height = math.max(56.0, 20 + scale.scale(12) + scale.scale(16) * 1.6);
    return Material(
      color: on ? Night.text : Night.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: SizedBox(
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: large
                    ? Text(
                        caption,
                        textAlign: TextAlign.center,
                        style: TodayType.caption.copyWith(
                          color: on ? const Color(0xFF4A4580) : Night.muted,
                        ),
                      )
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          caption,
                          style: TodayType.caption.copyWith(
                            color: on ? const Color(0xFF4A4580) : Night.muted,
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      number,
                      style: TodayType.title.copyWith(
                        color: on ? Night.night950 : Night.text,
                      ),
                    ),
                    if (locked) ...[
                      const SizedBox(width: 3),
                      Icon(
                        Icons.lock_outline_rounded,
                        size: 12,
                        color: on ? const Color(0xFF4A4580) : Night.muted,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
