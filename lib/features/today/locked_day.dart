import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';
import '../premium/paywall_page.dart';
import 'today_style.dart';

/// What a free account sees on a day after tomorrow: the day, a lock, and one way to open it.
class LockedDay extends StatelessWidget {
  const LockedDay({super.key, required this.date, required this.lang});
  final DateTime date;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final s = Strings(lang);
    String day;
    try {
      day = DateFormat('EEEE, d MMM', lang == 'hi' ? 'hi' : 'en').format(date);
    } catch (_) {
      day = '${date.day}/${date.month}';
    }
    return TodayCard(
      key: const ValueKey('locked-day'),
      padding: const EdgeInsets.all(Gap.l),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Night.surfaceRaised,
              border: Border.all(color: Night.line),
            ),
            child: const Icon(
              Icons.lock_outline_rounded,
              color: Night.gold,
              size: 26,
            ),
          ),
          const SizedBox(height: Gap.m),
          Text(day, textAlign: TextAlign.center, style: TodayType.caption),
          const SizedBox(height: 4),
          Text(
            s.dayLockedTitle,
            textAlign: TextAlign.center,
            style: TodayType.hero,
          ),
          const SizedBox(height: Gap.s),
          Text(
            s.dayLockedBody,
            textAlign: TextAlign.center,
            style: TodayType.body,
          ),
          const SizedBox(height: Gap.l),
          SizedBox(
            width: double.infinity,
            child: GlowButton(
              key: const ValueKey('locked-day-open'),
              label: s.seePremium,
              onTap: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const PaywallPage())),
            ),
          ),
        ],
      ),
    );
  }
}
