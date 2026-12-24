import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics.dart';
import '../../core/api/chat.dart';
import '../../core/api/models.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/auth.dart';
import '../../core/state/billing.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../ask/ask_screen.dart';
import 'today_style.dart';

/// "Suits today" and "Go easy on", side by side. Each shows its first suggestion and a small coloured "Ask why" button
/// that opens the chat with the question already waiting.
class SuggestionPair extends ConsumerWidget {
  const SuggestionPair({super.key, required this.card, required this.lang});
  final DayCard card;
  final String lang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings(lang);
    final signedIn = ref.watch(authProvider.select((a) => a.signedIn));
    final cards = <Widget>[
      if (card.dos.isNotEmpty)
        _Half(
          title: s.suitsToday,
          color: Night.teal,
          items: card.dos,
          question: s.whySuits,
          topic: 'suits_today',
          signedIn: signedIn,
          s: s,
          key: const ValueKey('suits-card'),
        ),
      if (card.donts.isNotEmpty)
        _Half(
          title: s.goEasyOn,
          color: Night.gold,
          items: card.donts,
          question: s.whyEasy,
          topic: 'go_easy',
          signedIn: signedIn,
          s: s,
          key: const ValueKey('goeasy-card'),
        ),
    ];
    if (cards.isEmpty) return const SizedBox.shrink();
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, c) in cards.indexed) ...[
            if (i > 0) const SizedBox(width: Gap.s),
            Expanded(child: c),
          ],
        ],
      ),
    );
  }
}

class _Half extends ConsumerWidget {
  const _Half({
    super.key,
    required this.title,
    required this.color,
    required this.items,
    required this.question,
    required this.topic,
    required this.signedIn,
    required this.s,
  });
  final String title;
  final Color color;
  final List<Suggestion> items;
  final String question;
  final String topic;
  final bool signedIn;
  final Strings s;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return TodayCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: TodayType.label.copyWith(color: color),
          ),
          const SizedBox(height: Gap.s),
          Text(items.first.display, style: TodayType.bodyStrong),
          if (signedIn) ...[
            const SizedBox(height: Gap.m),
            const Spacer(),
            Align(
              alignment: Alignment.centerLeft,
              child: _WhyButton(
                color: color,
                label: s.askWhy,
                onTap: () {
                  ref.read(analyticsProvider).event(AnalyticsEvent.whyTap, {
                    'topic': topic,
                    'premium': ref.read(isPremiumProvider) == true ? 1 : 0,
                  });
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AskTopicPage(
                        topic: AskTopic(
                          source: 'today',
                          label: title,
                          note:
                              '$title: ${items.map((e) => e.display).join(' ')}',
                          starters: [question, ...s.askStarters('today')],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A small button in its section's colour, clearly apart from the sentence above it.
class _WhyButton extends StatelessWidget {
  const _WhyButton({
    required this.color,
    required this.label,
    required this.onTap,
  });
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: .14),
      borderRadius: BorderRadius.circular(99),
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.chat_bubble_outline_rounded, size: 14, color: color),
              const SizedBox(width: Gap.s),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TodayType.caption.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
