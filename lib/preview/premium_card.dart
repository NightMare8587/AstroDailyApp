import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/tokens.dart';
import '../features/decision/decision_button.dart';
import 'session.dart';
import 'words.dart';

/// PREVIEW ONLY. In Me once "paid": what it costs and when, and the row that opens Google Play's page.
class PreviewPremiumCard extends ConsumerWidget {
  const PreviewPremiumCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(previewSessionProvider);
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        if (!session.premium) return const SizedBox.shrink();
        final w = W(Localizations.localeOf(context).languageCode);
        final yearly = session.plan == 'yearly';
        final title = !session.charged ? w.trialTitle : (yearly ? w.premiumYearly : w.premiumMonthly);
        final line = session.cancelled
            ? w.cancelled(session.until)
            : !session.charged
                ? w.trialFrom(session.until)
                : yearly
                    ? w.nextYearly
                : w.nextMonthly(session.until);
        return Container(
          key: const ValueKey('me-trial'),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          decoration: BoxDecoration(
              color: Night.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: Night.teal.withValues(alpha: .6))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const Icon(Icons.workspace_premium_rounded, size: 22, color: Night.gold),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w400, fontSize: 16))),
            ]),
            const SizedBox(height: 10),
            Text(line, key: const ValueKey('me-charge-line'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.4)),
            const SizedBox(height: 10),
            Divider(height: 1, color: Night.text.withValues(alpha: .14)),
            // Quiet, but a full row that stays in sight: Google Play wants the way to the subscription easy to find.
            InkWell(
              key: const ValueKey('manage-subscription'),
              onTap: () => showPreviewPlay(context, ref),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(children: [
                  Expanded(child: Text(w.manage, style: const TextStyle(fontSize: 14))),
                  const Icon(Icons.chevron_right_rounded, size: 20, color: Night.muted),
                ]),
              ),
            ),
          ]),
        );
      },
    );
  }
}

/// A stand-in for Google Play's own subscription page.
Future<void> showPreviewPlay(BuildContext context, WidgetRef ref) {
  final session = ref.read(previewSessionProvider);
  final w = W(session.lang);
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Night.dusk,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(w.playSheet, style: const TextStyle(fontSize: 13, color: Night.gold, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text('AstroDaily Premium · ${session.plan == 'yearly' ? '${w.yearly} ₹1,299' : '${w.monthly} ₹299'}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          DecisionButton(
            key: const ValueKey('play-cancel'),
            label: session.cancelled ? w.resub : w.cancelSub,
            onTap: () {
              session.setCancelled(!session.cancelled);
              refreshAccess(ref);
              Navigator.pop(sheet);
            },
          ),
          TextButton(onPressed: () => Navigator.pop(sheet), child: Text(w.close)),
        ]),
      ),
    ),
  );
}
