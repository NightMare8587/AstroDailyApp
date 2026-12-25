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

class DhruvLimitBar extends ConsumerWidget {
  const DhruvLimitBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    return Card(
      key: const ValueKey('dhruv-premium-card'),
      color: Night.surfaceRaised,
      margin: const EdgeInsets.only(bottom: 6),
      child: Padding(
        padding: const EdgeInsets.only(left: 12, right: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                s.dhruvPremium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              key: const ValueKey('ask-premium'),
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 44),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => PaywallPage.open(context, 'ask_limit'),
              child: Text(s.seePremium),
            ),
          ],
        ),
      ),
    );
  }
}

class DhruvSuggestions extends StatelessWidget {
  const DhruvSuggestions({
    super.key,
    required this.chips,
    required this.onPick,
  });

  final List<String> chips;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      key: const ValueKey('dhruv-suggestions'),
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < chips.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ActionChip(
                key: ValueKey('dhruv-chip-$i'),
                label: Text(chips[i], maxLines: 1),
                labelStyle: Theme.of(context).textTheme.labelMedium,
                visualDensity: VisualDensity.compact,
                shape: const StadiumBorder(),
                side: const BorderSide(color: Night.line),
                backgroundColor: Night.surface,
                onPressed: () => onPick(i),
              ),
            ),
        ],
      ),
    );
  }
}

class DhruvEarlierChatDivider extends StatelessWidget {
  const DhruvEarlierChatDivider({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        const Expanded(child: Divider(color: Night.line)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            label,
            style: const TextStyle(color: Night.muted, fontSize: 11),
          ),
        ),
        const Expanded(child: Divider(color: Night.line)),
      ],
    ),
  );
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
