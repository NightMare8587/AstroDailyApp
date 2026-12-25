import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/strings.dart';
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

String? formatDhruvReset(Strings s, DateTime? resetAt, DateTime now) {
  if (resetAt == null) return null;
  final local = resetAt.toLocal();
  final today = now.toLocal();
  final tomorrow = DateTime(today.year, today.month, today.day + 1);
  final clock = DateFormat('h:mm a', s.lang).format(local);
  final time = s.lang == 'en' ? clock.toLowerCase() : clock;
  if (DateUtils.isSameDay(local, today)) return time;
  if (DateUtils.isSameDay(local, tomorrow)) return s.dhruvNextDay(time);
  return s.dhruvDatedTime(time, DateFormat('d MMM', s.lang).format(local));
}

class DhruvLimitBar extends ConsumerWidget {
  const DhruvLimitBar({super.key, this.retryTime});

  final String? retryTime;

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
              child: FittedBox(
                alignment: AlignmentDirectional.centerStart,
                fit: BoxFit.scaleDown,
                child: Text(
                  retryTime == null
                      ? s.dhruvPremium
                      : s.dhruvRepliesAfter(retryTime!),
                  maxLines: 1,
                ),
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

class DhruvTopicTag extends ConsumerWidget {
  const DhruvTopicTag({
    super.key,
    required this.label,
    required this.onDismiss,
  });

  final String label;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Material(
        key: const ValueKey('ask-topic-chip'),
        color: Night.surfaceRaised,
        borderRadius: BorderRadius.circular(99),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 30),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, height: 1.2),
                ),
              ),
              IconButton(
                key: const ValueKey('ask-topic-dismiss'),
                tooltip: ref.watch(settingsProvider).s.close,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 30),
                style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                icon: const Icon(Icons.close_rounded, size: 16, color: Night.muted),
                onPressed: onDismiss,
              ),
            ],
          ),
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
    this.chipKeyPrefix = 'dhruv-chip',
    this.compact = false,
  });

  final List<String> chips;
  final ValueChanged<int> onPick;
  final String chipKeyPrefix;
  final bool compact;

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
                key: ValueKey('$chipKeyPrefix-$i'),
                label: Text(chips[i], maxLines: 1),
                labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(fontSize: compact ? 12 : null),
                labelPadding: compact ? const EdgeInsets.symmetric(horizontal: 4) : null,
                padding: compact ? EdgeInsets.zero : null,
                materialTapTargetSize: compact ? MaterialTapTargetSize.shrinkWrap : null,
                visualDensity: compact ? const VisualDensity(horizontal: -4, vertical: -4) : VisualDensity.compact,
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
