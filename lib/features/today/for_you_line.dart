import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics.dart';
import '../../core/api/models.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/billing.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../../preview/flags.dart';
import 'today_style.dart';

/// The person's own line inside "Best time today", and the sheet that says why. The words differ by level, so the
/// colour is never the only sign.
class ForYouLine extends ConsumerWidget {
  const ForYouLine({super.key, required this.line, required this.s});
  final ForYou line;
  final Strings s;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = switch (line.level) {
      ForYouLevel.good => Night.teal,
      ForYouLevel.normal => Night.cyan,
      ForYouLevel.finish => Night.gold,
    };
    return Container(
      key: const ValueKey('for-you-line'),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(
        color: Night.surfaceRaised,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: color.withValues(alpha: .22),
              shape: BoxShape.circle,
            ),
            child: _Mark(good: line.level == ForYouLevel.good, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.forYou.toUpperCase(),
                    style: TodayType.label.copyWith(color: Night.muted),
                  ),
                  Text(
                    // The last two words stay together, so no line holds one short word.
                    line.headline.replaceFirst(RegExp(r' (?=\S+$)'), '\u00a0'),
                    style: TodayType.bodyStrong.copyWith(
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),
          TextButton(
            key: const ValueKey('for-you-why'),
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              // Preview: light enough to read (the theme's violet is under 4.5 : 1 here).
              foregroundColor: previewBuild26 ? const Color(0xFFC4AEFF) : null,
            ),
            onPressed: () => _why(context, ref),
            child: Text(
              s.timingWhy,
              semanticsLabel: '${s.forYou}: ${s.timingWhy}',
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _why(BuildContext context, WidgetRef ref) {
    ref.read(analyticsProvider).event(AnalyticsEvent.whyTap, {
      'topic': 'for_you',
      'premium': ref.read(isPremiumProvider) == true ? 1 : 0,
    });
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Night.dusk,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, Gap.l),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(switch (line.level) {
                  ForYouLevel.good => s.forYouGoodTitle,
                  ForYouLevel.normal => s.forYouNormalTitle,
                  ForYouLevel.finish => s.forYouFinishTitle,
                }, style: TodayType.title),
              ),
              for (final reason in line.reasons)
                Padding(
                  padding: const EdgeInsets.only(top: Gap.s),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 24,
                        height: 20,
                        child: _Mark(
                          good: reason.good,
                          color: reason.good ? Night.teal : Night.gold,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          reason.text,
                          style: TodayType.body.copyWith(color: Night.text),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: Gap.m),
              Text(s.forYouNames(line.names), style: TodayType.caption),
            ],
          ),
        ),
      ),
    );
  }
}

/// A tick for good, a dot otherwise. The words beside it say the same, so screen readers skip it.
class _Mark extends StatelessWidget {
  const _Mark({required this.good, required this.color});
  final bool good;
  final Color color;

  @override
  Widget build(BuildContext context) => Center(
    child: Icon(
      good ? Icons.check_rounded : Icons.circle,
      size: good ? 18 : 8,
      color: color,
    ),
  );
}
