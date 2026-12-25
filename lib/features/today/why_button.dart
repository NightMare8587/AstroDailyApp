import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/analytics/analytics.dart';
import '../../core/api/chat.dart';
import '../../core/api/models.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/auth.dart';
import '../../core/state/billing.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../ask/open_dhruv.dart';
import 'today_style.dart';

String _friendlyDate(String date, String lang) {
  try {
    return DateFormat('d MMM y', lang).format(DateTime.parse(date));
  } catch (_) {
    return date;
  }
}

/// Shows the explanation already supplied for a timing or verdict.
class WhyButton extends ConsumerWidget {
  const WhyButton({
    super.key,
    required this.s,
    required this.source,
    this.analyticsTopic,
    required this.label,
    required this.reasons,
  });

  WhyButton.dayWindow({
    super.key,
    required this.s,
    required this.source,
    this.analyticsTopic,
    required String date,
    required TimeWindow window,
  }) : label = '${window.label} · ${window.range} · ${_friendlyDate(date, s.lang)}',
       reasons = [?window.reason];

  final Strings s;
  final String source;
  final String? analyticsTopic;
  final String label;
  final Iterable<String> reasons;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lines = reasons
        .map((reason) => reason.trim())
        .where((reason) => reason.isNotEmpty)
        .toSet();
    if (lines.isEmpty) return const SizedBox.shrink();
    final signedIn = ref.watch(authProvider.select((auth) => auth.signedIn));
    return TextButton(
      onPressed: () async {
        ref.read(analyticsProvider).event(AnalyticsEvent.whyTap, {
          'topic': analyticsTopic ?? source,
          'premium': ref.read(isPremiumProvider) == true ? 1 : 0,
        });
        final ask = await showModalBottomSheet<bool>(
          context: context,
          backgroundColor: Night.dusk,
          showDragHandle: true,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (sheetContext) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, Gap.l),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TodayType.title),
                  for (final line in lines)
                    Padding(
                      padding: const EdgeInsets.only(top: Gap.s),
                      child: Text(
                        line,
                        style: TodayType.body.copyWith(color: Night.text),
                      ),
                    ),
                  if (signedIn) ...[
                    const SizedBox(height: Gap.m),
                    LightPillButton(
                      label: s.askTheGuide,
                      onTap: () => Navigator.pop(sheetContext, true),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
        if (ask != true || !context.mounted) return;
        final topic = AskTopic(
          source: source,
          label: String.fromCharCodes(label.runes.take(80)),
          note: String.fromCharCodes(
            '$label\n${lines.join('\n')}'.runes.take(600),
          ),
          starters: s.askStarters(source),
        );
        openDhruvTopic(context, topic);
      },
      child: Text(s.timingWhy),
    );
  }
}
