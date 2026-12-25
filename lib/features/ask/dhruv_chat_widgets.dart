import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../../core/toast.dart';
import '../premium/paywall_page.dart';

class DhruvTyping extends StatelessWidget {
  const DhruvTyping({super.key, required this.onEnd, required this.label});

  final VoidCallback onEnd;
  final String label;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key: const ValueKey('dhruv-welcome-typing'),
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 680),
    onEnd: onEnd,
    builder: (context, progress, _) => Semantics(
      label: label,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 3,
                  vertical: 12,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Night.violet.withValues(
                      alpha: (progress * 4 - i + .3).clamp(.3, 1.0).toDouble(),
                    ),
                  ),
                  child: const SizedBox.square(dimension: 6),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class DhruvLimitCard extends ConsumerWidget {
  const DhruvLimitCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    return Card(
      key: const ValueKey('dhruv-premium-card'),
      color: Night.surfaceRaised,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        child: Row(
          children: [
            Expanded(child: Text(s.dhruvPremium)),
            TextButton(
              key: const ValueKey('ask-premium'),
              onPressed: () => PaywallPage.open(context, 'ask_limit'),
              child: Text(s.seePremium),
            ),
          ],
        ),
      ),
    );
  }
}

class ReportableDhruvText extends ConsumerWidget {
  const ReportableDhruvText(this.text, {super.key});

  final String text;

  Future<void> _report(WidgetRef ref) async {
    final context = ref.context;
    final s = ref.read(settingsProvider).s;
    final desk = ref.read(helpDeskProvider);
    final toaster = ref.read(toasterProvider);
    final opened = await desk?.compose(
      subject: s.dhruvReportSubject,
      body: text,
    );
    if (context.mounted && opened != true) {
      toaster.info(s.helpNoMail, duration: const Duration(seconds: 6));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final label = ref.watch(settingsProvider).s.dhruvReport;
    return Semantics(
      customSemanticsActions: {
        CustomSemanticsAction(label: label): () => _report(ref),
      },
      child: SelectableText(
        text,
        style: const TextStyle(height: 1.5),
        contextMenuBuilder: (context, editable) =>
            AdaptiveTextSelectionToolbar.buttonItems(
              anchors: editable.contextMenuAnchors,
              buttonItems: [
                ContextMenuButtonItem(
                  label: label,
                  onPressed: () {
                    ContextMenuController.removeAny();
                    _report(ref);
                  },
                ),
                ...editable.contextMenuButtonItems,
              ],
            ),
      ),
    );
  }
}
