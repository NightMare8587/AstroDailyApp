import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics.dart';
import '../../core/api/chat.dart';
import '../../core/push/dhruv_push.dart';
import '../../core/state/ask.dart';
import '../../core/state/auth.dart';
import '../../core/state/billing.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../auth/birth_details_page.dart';
import 'dhruv_avatar.dart';
import 'dhruv_chat_widgets.dart';
import 'open_dhruv.dart';

class AskScreen extends ConsumerWidget {
  const AskScreen({super.key, this.active = true, this.openedPush, this.topic, this.onDismissTopic});

  final bool active;
  final DhruvPush? openedPush;
  final AskTopic? topic;
  final VoidCallback? onDismissTopic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final signedIn = ref.watch(authProvider.select((a) => a.signedIn));
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(
            key: const ValueKey('dhruv-header'),
            children: [
              const DhruvAvatar(size: 36),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.dhruv, style: Theme.of(context).textTheme.titleMedium),
                    Text(s.dhruvSubtitle, style: const TextStyle(color: Night.muted, fontSize: 11)),
                  ],
                ),
              ),
              if (signedIn && ref.watch(askProvider.select((a) => a.messages.isNotEmpty && !a.sending && !a.welcomePending)))
                IconButton(
                  key: const ValueKey('ask-clear'),
                  tooltip: s.askClear,
                  icon: const Icon(Icons.delete_outline_rounded, color: Night.muted, size: 20),
                  onPressed: () => _confirmClear(context, ref),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: signedIn
                ? _Chat(active: active, openedPush: openedPush, topic: topic, onDismissTopic: onDismissTopic)
                : Align(
                    alignment: Alignment.topCenter,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: Night.line)),
                      child: Text(s.askSignIn, key: const ValueKey('ask-text'), style: const TextStyle(height: 1.55)),
                    ),
                  ),
          ),
        ]),
      ),
    );
  }
}

Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
  final s = ref.read(settingsProvider).s;
  final yes = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: Night.surface,
      title: Text(s.askClearTitle),
      content: Text(s.askClearBody),
      actions: [
        TextButton(key: const ValueKey('ask-clear-no'), onPressed: () => Navigator.pop(c, false), child: Text(s.cancel)),
        TextButton(key: const ValueKey('ask-clear-yes'), onPressed: () => Navigator.pop(c, true), child: Text(s.askClear)),
      ],
    ),
  );
  if (yes == true && context.mounted) await ref.read(askProvider.notifier).clear();
}

class _Chat extends ConsumerStatefulWidget {
  const _Chat({this.topic, this.active = true, this.openedPush, this.onDismissTopic});
  final AskTopic? topic;
  final bool active;
  final DhruvPush? openedPush;
  final VoidCallback? onDismissTopic;

  @override
  ConsumerState<_Chat> createState() => _ChatState();
}

class _ChatState extends ConsumerState<_Chat> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  final _openedMessage = GlobalKey();
  DhruvPush? _focusedPush;
  DhruvWelcome? _attemptedWelcome;

  @override
  void initState() {
    super.initState();
    _focusedPush = widget.openedPush;
    _positionChat();
  }

  @override
  void didUpdateWidget(covariant _Chat oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.openedPush != oldWidget.openedPush) {
      _focusedPush = widget.openedPush;
      _positionChat();
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _positionChat() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_openedMessage.currentContext case final target?) {
        Scrollable.ensureVisible(target, alignment: .2);
      } else if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> _send(String text) async {
    final t = text.trim();
    final state = ref.read(askProvider);
    if (t.isEmpty || state.sending || state.welcomePending) return;
    if (_focusedPush != null || state.welcome != null) {
      setState(() {
        _focusedPush = null;
        _attemptedWelcome = state.welcome;
      });
    }
    _text.clear();
    final topic = widget.topic;
    final ok = await ref.read(askProvider.notifier).send(t, topic: topic);
    if (!ok && mounted && widget.topic == topic && _text.text.isEmpty) _text.text = text; // put it back so it can be sent again
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).s;
    final st = ref.watch(askProvider);
    ref.listen(askProvider.select((a) => (a.messages, a.sending, a.welcomePending, a.remaining, a.problem, a.topicRemaining, a.topicProblem, a.resetTimes, a.messages.isEmpty ? 0 : a.messages.last.text.length)), (_, _) => _positionChat());
    if (st.loading) {
      return const Center(child: CircularProgressIndicator(key: ValueKey('ask-loading')));
    }
    if (st.needsBirth) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(s.dhruvBirth, textAlign: TextAlign.center),
          TextButton(
            key: const ValueKey('dhruv-add-birth'),
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BirthDetailsPage()));
              if (mounted && ref.read(askProvider).needsBirth) {
                await ref.read(askProvider.notifier).load();
              }
            },
            child: Text(s.addBirth),
          ),
        ]),
      );
    }
    if (st.loadFailed) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(s.loadError, key: const ValueKey('ask-load-failed'), style: const TextStyle(color: Night.muted)),
          const SizedBox(height: 12),
          TextButton(key: const ValueKey('ask-retry'), onPressed: () => ref.read(askProvider.notifier).load(), child: Text(s.retry)),
        ]),
      );
    }
    final topic = widget.topic;
    final remaining = topic == null ? st.remaining : st.topicRemaining;
    final activeProblem = topic == null ? st.problem : st.topicProblem;
    final resetAt = topic == null ? st.resetTimes.main : st.resetTimes.topic;
    final capped = resetAt != null || activeProblem == AskProblem.limit || remaining == 0;
    final dhruvFreeCap = capped && ref.watch(isPremiumProvider) == false;
    final retryTime = formatDhruvReset(s, resetAt, ref.read(askClockProvider)());
    final limitLine = capped ? (retryTime == null ? s.dhruvLater : s.dhruvAfter(retryTime)) : null;
    final welcome = st.welcome;
    final showChips = topic == null && welcome != null &&
        welcome != _attemptedWelcome &&
        !st.welcomePending &&
        !st.sending &&
        !capped &&
        !st.messages.skip(st.earlierMessageCount).any((message) => message.mine);
    final problem = switch (activeProblem) {
      AskProblem.limit => null,
      AskProblem.rate => s.dhruvRate,
      AskProblem.down => s.askDown,
      AskProblem.other => s.askFailed,
      null => null,
    };
    return Column(children: [
      Expanded(
        child: topic == null && st.messages.isEmpty && !st.sending && !capped
            ? _Suggestions(onPick: _send)
            : _messages(st, limitLine: limitLine),
      ),
      if (problem != null && !capped)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(problem, key: const ValueKey('ask-problem'), style: const TextStyle(color: Night.rose, fontSize: 13)),
        ),
      if (remaining != null && !capped)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(s.askLeft(remaining), key: const ValueKey('ask-left'), style: const TextStyle(color: Night.muted, fontSize: 12)),
        ),
      if (topic != null) ...[
        DhruvTopicTag(label: s.askAboutChip(topic.label), onDismiss: widget.onDismissTopic),
        if (!capped && !st.sending && !st.welcomePending && topic.starters.isNotEmpty)
          DhruvSuggestions(
            key: ObjectKey(topic),
            chips: topic.starters,
            chipKeyPrefix: 'ask-suggestion',
            onPick: (index) => _send(topic.starters[index]),
          ),
      ],
      if (showChips)
        DhruvSuggestions(
          chips: welcome.chips,
          onPick: (index) {
            ref.read(analyticsProvider).event(AnalyticsEvent.dhruvChipTap, {'index': index});
            _send(welcome.chips[index]);
          },
        ),
      if (dhruvFreeCap)
        DhruvLimitBar(retryTime: retryTime),
      if (!capped)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [
            Expanded(
              child: TextField(
                key: const ValueKey('ask-input'),
                controller: _text,
                style: Theme.of(context).textTheme.bodyMedium,
                enabled: !st.welcomePending,
                minLines: 1,
                maxLines: 4,
                maxLength: 1000,
                buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: s.askHint,
                  hintMaxLines: 1,
                  hintStyle: TextStyle(color: Night.muted.withValues(alpha: .55)),
                  filled: true,
                  fillColor: Night.surface,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: Night.line)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: Night.line)),
                ),
                onSubmitted: _send,
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              key: const ValueKey('ask-send'),
              tooltip: s.askSend,
              iconSize: 20,
              style: IconButton.styleFrom(minimumSize: const Size.square(40)),
              onPressed: st.sending || st.welcomePending ? null : () => _send(_text.text),
              icon: const Icon(Icons.arrow_upward_rounded),
            ),
          ]),
        ),
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(s.askDisclaimer, key: const ValueKey('ask-disclaimer'), textAlign: TextAlign.center, style: TextStyle(color: Night.muted.withValues(alpha: .7), fontSize: 11)),
      ),
    ]);
  }
  Widget _messages(AskState st, {required String? limitLine}) {
    final s = ref.watch(settingsProvider).s;
    final welcome = st.welcome;
    final welcomeIndex = st.messages.indexWhere((m) => !m.mine && m.text == welcome?.message);
    final push = _focusedPush;
    final openedIndex = push != null && push.conversationId == st.conversationId
        ? st.messages.lastIndexWhere((m) => !m.mine && m.text == push.body)
        : -1;
    final rows = <Widget>[
      for (var i = 0; i < st.messages.length; i++) ...[
        if (i > 0 && i == st.earlierMessageCount)
          DhruvEarlierChatDivider(label: s.dhruvEarlierChat),
        if (!st.welcomePending || i != welcomeIndex)
          _Bubble(
            key: i == openedIndex ? _openedMessage : null,
            highlighted: i == openedIndex,
            reportable: !st.sending || i < st.messages.length - 1,
            text: st.messages[i].text,
            mine: st.messages[i].mine,
          ),
      ],
      if (st.welcomePending && widget.active)
        DhruvTyping(label: s.askThinking, onEnd: () => ref.read(askProvider.notifier).revealWelcome()),
      if (st.sending && (st.messages.isEmpty || st.messages.last.mine)) const _Typing(),
      if (limitLine != null) _Bubble(key: const ValueKey('ask-problem'), text: limitLine, mine: false),
    ];
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.only(bottom: 8),
      // Build all rows for an opened push so an older message can be scrolled into view.
      children: openedIndex < 0 ? rows : [Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows)],
    );
  }
}

class _Suggestions extends ConsumerWidget {
  const _Suggestions({required this.onPick});
  final void Function(String) onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final starters = s.askSuggestions;
    return ListView(children: [
      for (var i = 0; i < starters.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: InkWell(
            key: ValueKey('ask-suggestion-$i'),
            borderRadius: BorderRadius.circular(18),
            onTap: () => onPick(starters[i]),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: Night.line)),
              child: Row(children: [
                Expanded(child: Text(starters[i])),
              ]),
            ),
          ),
        ),
    ]);
  }
}


class _Bubble extends StatelessWidget {
  const _Bubble({super.key, required this.text, required this.mine, this.highlighted = false, this.reportable = false});
  final String text;
  final bool mine, highlighted, reportable;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width * .78;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: width),
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          gradient: mine ? Night.glowDeep : null,
          color: mine ? null : Night.surface,
          borderRadius: BorderRadius.circular(16),
          border: mine ? null : Border.all(color: highlighted ? Night.violet : Night.line),
        ),
        child: !mine && reportable
            ? ReportableDhruvText(text)
            : SelectableText(text, style: TextStyle(height: 1.5, color: mine ? Colors.white : null)),
      ),
    );
  }
}

class _Typing extends ConsumerWidget {
  const _Typing();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        key: const ValueKey('ask-typing'),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: Night.line)),
        child: Text(s.askThinking, style: const TextStyle(color: Night.muted)),
      ),
    );
  }
}

/// The "Ask about this" button opens Dhruv with [topic]. Hidden when signed out, since the guide
/// needs a birth chart.
class AskAboutButton extends ConsumerWidget {
  const AskAboutButton({super.key, required this.topic});
  final AskTopic topic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(authProvider.select((a) => a.signedIn))) return const SizedBox.shrink();
    final s = ref.watch(settingsProvider).s;
    return OutlinedButton.icon(
      key: ValueKey('ask-about-${topic.source}'),
      onPressed: () => openDhruvTopic(context, topic),
      icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
      label: Text(s.askAbout),
      style: OutlinedButton.styleFrom(
        foregroundColor: Night.text,
        side: const BorderSide(color: Night.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
    );
  }
}
