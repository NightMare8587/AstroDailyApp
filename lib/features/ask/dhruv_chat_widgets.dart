import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_client.dart';
import '../../core/i18n/strings.dart';
import '../../core/i18n/open_start_strings.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../../core/toast.dart';
import '../premium/paywall_page.dart';
import '../premium/premium_button.dart';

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
  final clock = DateFormat(s.lang == 'hi' ? 'H:mm' : 'h:mm a', s.lang).format(local);
  final time = s.lang == 'en' ? clock.toLowerCase() : clock;
  if (DateUtils.isSameDay(local, today)) return time;
  if (DateUtils.isSameDay(local, tomorrow)) return s.dhruvNextDay(time);
  return s.dhruvDatedTime(time, DateFormat('d MMM', s.lang).format(local));
}

class DhruvLimitBar extends ConsumerWidget {
  const DhruvLimitBar({super.key, this.retryTime, this.limitKind});

  final String? limitKind;

  final String? retryTime;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final kind = limitKind;
    final time = retryTime;
    if (kind != null) {
      return SizedBox(
        width: double.infinity,
        child: Card(
          key: const ValueKey('dhruv-premium-card'),
          color: Night.surfaceRaised,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(kind == 'first_day' ? s.limitFirstDay : s.limitDaily,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(time == null ? s.nextFreeQuestionTomorrow : s.nextFreeQuestion(time),
                    style: const TextStyle(color: Night.muted, fontSize: 13)),
                const SizedBox(height: 10),
                PremiumButton(
                  actionKey: const ValueKey('ask-premium'),
                  label: s.seePremium,
                  onTap: () => PaywallPage.open(context, 'ask_limit'),
                ),
              ],
            ),
          ),
        ),
      );
    }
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

/// One-tap answers under a message Dhruv started. They wrap, so all of them show on a small screen or with large text.
class DhruvReplyChips extends StatelessWidget {
  const DhruvReplyChips({super.key, required this.chips, required this.onPick});

  final List<String> chips;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelMedium;
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 6),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (i, chip) in chips.indexed)
            MergeSemantics(child: Semantics(
              button: true,
              child: Material(
                color: Night.surface,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: Night.line)),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: ValueKey('reply-chip-$i'),
                  onTap: () => onPick(chip),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      child: Center(widthFactor: 1, heightFactor: 1, child: Text(chip, style: style)),
                    ),
                  ),
                ),
              ),
            )),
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
  const ReportableDhruvText(this.text, {super.key, this.conversationId, this.onSelecting});

  final String text;
  final String? conversationId;
  final ValueChanged<bool>? onSelecting;

  Future<void> _report(BuildContext context, WidgetRef ref) async {
    final s = ref.read(settingsProvider).s;
    final toaster = ref.read(toasterProvider);
    final sent = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Night.dusk,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _DhruvReportSheet(
        text: text,
        conversationId: conversationId,
      ),
    );
    if (sent == true) {
      toaster.success(s.dhruvReportThanks, key: const ValueKey('dhruv-report-thanks'));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final label = ref.watch(settingsProvider).s.dhruvReport;
    return Semantics(
      customSemanticsActions: {
        CustomSemanticsAction(label: label): () => _report(context, ref),
      },
      child: SelectableText(
        text,
        style: const TextStyle(height: 1.5),
        onSelectionChanged: (selection, cause) =>
            onSelecting?.call(!selection.isCollapsed),
        contextMenuBuilder: (menuContext, editable) =>
            AdaptiveTextSelectionToolbar.buttonItems(
              anchors: editable.contextMenuAnchors,
              buttonItems: [
                ContextMenuButtonItem(
                  label: label,
                  onPressed: () {
                    ContextMenuController.removeAny();
                    _report(context, ref);
                  },
                ),
                ...editable.contextMenuButtonItems,
              ],
            ),
      ),
    );
  }
}

class _DhruvReportSheet extends ConsumerStatefulWidget {
  const _DhruvReportSheet({required this.text, this.conversationId});

  final String text;
  final String? conversationId;

  @override
  ConsumerState<_DhruvReportSheet> createState() => _DhruvReportSheetState();
}

class _DhruvReportSheetState extends ConsumerState<_DhruvReportSheet> {
  final _note = TextEditingController();
  String? _reason;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final reason = _reason;
    if (reason == null || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    final s = ref.read(settingsProvider).s;
    try {
      await ref.read(apiClientProvider).reportDhruvReply(
        reason: reason,
        messageText: widget.text,
        note: _note.text,
        conversationId: widget.conversationId,
      );
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e.status == 429 ? s.dhruvRate : s.dhruvReportFailed;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = s.dhruvReportFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).s;
    final reasons = [
      ('inaccurate', s.dhruvReportInaccurate),
      ('offensive', s.dhruvReportOffensive),
      ('harmful', s.dhruvReportHarmful),
      ('other', s.dhruvReportOther),
    ];
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            key: const ValueKey('dhruv-report-sheet'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s.dhruvReportTitle, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                s.dhruvReportSubtitle,
                style: const TextStyle(color: Night.muted, fontSize: 13),
              ),
              const SizedBox(height: 12),
              for (final (code, label) in reasons)
                InkWell(
                  key: ValueKey('dhruv-report-reason-$code'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: _sending ? null : () => setState(() => _reason = code),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                    child: Row(
                      children: [
                        Icon(
                          _reason == code
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 20,
                          color: _reason == code ? Night.violet : Night.muted,
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Text(label)),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey('dhruv-report-note'),
                controller: _note,
                enabled: !_sending,
                minLines: 2,
                maxLines: 3,
                maxLength: 500,
                buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                decoration: InputDecoration(
                  hintText: s.dhruvReportNoteHint,
                  hintStyle: TextStyle(color: Night.muted.withValues(alpha: .6)),
                  filled: true,
                  fillColor: Night.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Night.line),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Night.line),
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  key: const ValueKey('dhruv-report-error'),
                  style: const TextStyle(color: Night.rose, fontSize: 13),
                ),
              ],
              const SizedBox(height: 12),
              FilledButton(
                key: const ValueKey('dhruv-report-send'),
                onPressed: _reason == null || _sending ? null : _submit,
                child: _sending
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(s.askSend),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
