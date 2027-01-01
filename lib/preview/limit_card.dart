import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/tokens.dart';
import '../features/premium/paywall_page.dart';
import 'session.dart';
import 'words.dart';

/// PREVIEW ONLY. The Dhruv limit, as a card in the chat where the composer was.
class PreviewLimitCard extends ConsumerWidget {
  const PreviewLimitCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = W(Localizations.localeOf(context).languageCode);
    final firstDay = ref.watch(previewSessionProvider).api.firstDay;
    return Container(
      key: const ValueKey('dhruv-premium-card'),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Night.surfaceRaised, borderRadius: BorderRadius.circular(20)),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(w.limitTitle(firstDay: firstDay), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.35)),
        const SizedBox(height: 4),
        Text(w.limitNext, style: TextStyle(fontSize: 14, height: 1.4, fontWeight: FontWeight.w400, color: Night.text.withValues(alpha: .78))),
        const SizedBox(height: 16),
        FilledButton(
          key: const ValueKey('ask-premium'),
          onPressed: () => PaywallPage.open(context, 'ask_limit'),
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF6446E6), minimumSize: const Size.fromHeight(50), shape: const StadiumBorder()),
          child: Text(w.seePremium, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white)),
        ),
      ]),
    );
  }
}
