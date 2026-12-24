import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../today/today_style.dart';
import 'paywall_page.dart';

/// A part of the app that is for paying users: says so and opens the Premium page. Styled like the Today cards.
class LockCard extends StatelessWidget {
  const LockCard({super.key, required this.title, required this.line, required this.feature});
  final String title;
  final String line;
  final String feature;

  @override
  Widget build(BuildContext context) {
    return TodayCard(
      onTap: () => PaywallPage.openLocked(context, feature),
      child: Row(
        children: [
          const Icon(Icons.lock_outline_rounded, color: Night.gold, size: 24),
          const SizedBox(width: Gap.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TodayType.title),
                const SizedBox(height: 2),
                Text(line, style: TodayType.body.copyWith(color: Night.gold, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: Night.muted),
        ],
      ),
    );
  }
}
