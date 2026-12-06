import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/chat.dart';
import '../../core/state/ask.dart';
import '../../core/state/auth.dart';
import '../../core/state/billing.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../premium/paywall_page.dart';

class AskScreen extends ConsumerWidget {
  const AskScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final signedIn = ref.watch(authProvider.select((a) => a.signedIn));
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(s.ask, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 22))),
            if (signedIn && ref.watch(askProvider.select((a) => a.messages.isNotEmpty && !a.sending)))
              IconButton(
                key: const ValueKey('ask-clear'),
                tooltip: s.askClear,
                icon: const Icon(Icons.delete_outline_rounded, color: Night.muted),
                onPressed: () => _confirmClear(context, ref),
              ),
          ]),
          const SizedBox(height: 16),
          Expanded(
            child: signedIn
                ? const _Chat()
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
  if (yes == true) await ref.read(askProvider.notifier).clear();
}

class _Chat extends ConsumerStatefulWidget {
  const _Chat({this.topic});
  final AskTopic? topic;

  @override
  ConsumerState<_Chat> createState() => _ChatState();
}

class _ChatState extends ConsumerState<_Chat> {
  final _text = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Future<void> _send(String text) async {
    final t = text.trim();
    if (t.isEmpty) return;
    _text.clear();
    final ok = await ref.read(askFor(widget.topic).notifier).send(t);
    if (!ok && mounted && _text.text.isEmpty) _text.text = t; // put it back so it can be sent again
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).s;
    final st = ref.watch(askFor(widget.topic));
    ref.listen(askFor(widget.topic).select((a) => (a.messages.length, a.sending, a.messages.isEmpty ? 0 : a.messages.last.text.length)), (_, _) => _toEnd());
    if (st.loading) {
      return const Center(child: CircularProgressIndicator(key: ValueKey('ask-loading')));
    }
    if (st.loadFailed) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(s.loadError, key: const ValueKey('ask-load-failed'), style: const TextStyle(color: Night.muted)),
          const SizedBox(height: 12),
          TextButton(key: const ValueKey('ask-retry'), onPressed: () => ref.read(askFor(widget.topic).notifier).load(), child: Text(s.retry)),
        ]),
      );
    }
    final problem = switch (st.problem) {
      AskProblem.limit => s.askLimit,
      AskProblem.down => s.askDown,
      AskProblem.other => s.askFailed,
      null => null,
    };
    return Column(children: [
      Expanded(
        child: st.messages.isEmpty && !st.sending
            ? _Suggestions(onPick: _send, topic: widget.topic)
            : ListView(controller: _scroll, padding: const EdgeInsets.only(bottom: 8), children: [
                for (final m in st.messages) _Bubble(text: m.text, mine: m.mine),
                if (st.sending && (st.messages.isEmpty || st.messages.last.mine)) const _Typing(),
              ]),
      ),
      if (problem != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Expanded(child: Text(problem, key: const ValueKey('ask-problem'), style: const TextStyle(color: Night.rose, fontSize: 13))),
            // The free messages are used up: the way on is Premium.
            if (st.problem == AskProblem.limit && ref.watch(isPremiumProvider) != true)
              TextButton(key: const ValueKey('ask-premium'), onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PaywallPage())), child: Text(s.seePremium)),
          ]),
        ),
      if (st.remaining != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(s.askLeft(st.remaining!), key: const ValueKey('ask-left'), style: const TextStyle(color: Night.muted, fontSize: 12)),
        ),
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Expanded(
            child: TextField(
              key: const ValueKey('ask-input'),
              controller: _text,
              minLines: 1,
              maxLines: 4,
              maxLength: 1000,
              buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: s.askHint,
                hintStyle: TextStyle(color: Night.muted.withValues(alpha: .55)),
                filled: true,
                fillColor: Night.surface,
                contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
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
            onPressed: st.sending ? null : () => _send(_text.text),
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
}

class _Suggestions extends ConsumerWidget {
  const _Suggestions({required this.onPick, this.topic});
  final void Function(String) onPick;
  final AskTopic? topic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final starters = (topic?.starters.isNotEmpty ?? false) ? topic!.starters : s.askSuggestions;
    return ListView(children: [
      if (topic != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(s.askTry.toUpperCase(), style: const TextStyle(fontSize: 12, letterSpacing: 1.2, color: Night.muted, fontWeight: FontWeight.w700))),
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
                if (topic != null) ...[const Icon(Icons.auto_awesome_rounded, size: 16, color: Night.violet), const SizedBox(width: 10)],
                Expanded(child: Text(starters[i])),
              ]),
            ),
          ),
        ),
    ]);
  }
}


class _Bubble extends StatelessWidget {
  const _Bubble({required this.text, required this.mine});
  final String text;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width * .78;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: width),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          gradient: mine ? Night.glowDeep : null,
          color: mine ? null : Night.surface,
          borderRadius: BorderRadius.circular(20),
          border: mine ? null : Border.all(color: Night.line),
        ),
        child: SelectableText(text, style: TextStyle(height: 1.5, color: mine ? Colors.white : null)),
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

/// A new chat opened from another screen, about what the person was looking at there. Closing it leaves the Ask tab's
/// ongoing chat as it was.
class AskTopicPage extends ConsumerWidget {
  const AskTopicPage({super.key, required this.topic});
  final AskTopic topic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    return StarryBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 20, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                IconButton(key: const ValueKey('ask-topic-back'), onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded)),
                Text(s.ask, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 22)),
              ]),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 0, 14),
                child: Container(
                  key: const ValueKey('ask-topic-chip'),
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
                  decoration: BoxDecoration(
                    color: Night.surface.withValues(alpha: .85),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Night.violet.withValues(alpha: .55)),
                  ),
                  child: Row(children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: const BoxDecoration(shape: BoxShape.circle, gradient: Night.glowDeep),
                      child: const Icon(Icons.auto_awesome_rounded, size: 18, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(s.askAboutChip(topic.label), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.3))),
                  ]),
                ),
              ),
              Expanded(child: Padding(padding: const EdgeInsets.only(left: 12), child: _Chat(topic: topic))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The "Ask about this" button: opens a new chat with the guide about [topic]. Hidden when signed out, since the guide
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
      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AskTopicPage(topic: topic))),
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
