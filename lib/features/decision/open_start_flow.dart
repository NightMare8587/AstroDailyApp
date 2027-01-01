import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/decision.dart';
import '../../core/api/chat.dart';
import '../../core/api/models.dart';
import '../../core/i18n/open_start_strings.dart';
import '../../core/state/ask.dart';
import '../../core/state/auth.dart';
import '../../core/state/billing.dart';
import '../../core/state/decision.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../ask/ask_screen.dart';
import '../premium/offer_paywall_page.dart';
import 'answer_screen.dart';
import 'decision_screen.dart';

String openStartDoneKey(String account) => 'open_start_done_$account';

/// Retries reporting a view if the application closed or was offline before the server acknowledged it.
Future<void> syncEarlyPaywall(WidgetRef ref, AppUser user) async {
  final prefs = ref.read(sharedPreferencesProvider);
  final key = 'early_paywall_pending_${user.id}';
  if (prefs.getBool(key) != true ||
      ref.read(authProvider).user?.id != user.id) {
    return;
  }
  try {
    if (user.earlyPaywall) await ref.read(apiClientProvider).paywallSeen();
    await prefs.remove(key);
  } catch (_) {
    // A later launch or resume can report this same view.
  }
}

class OpenStartFlow extends ConsumerStatefulWidget {
  const OpenStartFlow({super.key, required this.account, required this.onDone});
  final AppUser account;
  final VoidCallback onDone;

  @override
  ConsumerState<OpenStartFlow> createState() => _OpenStartFlowState();
}

class _OpenStartFlowState extends ConsumerState<OpenStartFlow> {
  bool _newAnswer = false;
  bool _finishing = false;
  (String, AskTopic)? _followUp;
  bool _sending = false;
  bool _chatActivated = false;
  bool _replyFailed = false;
  bool _replied = false;
  bool _safetyReply = false;
  Timer? _readTime;

  void _sendWhenReady() {
    final followUp = _followUp;
    if (followUp == null ||
        _replied ||
        _sending ||
        _replyFailed ||
        _finishing) {
      return;
    }
    if (!_chatActivated) {
      _chatActivated = true;
      ref.read(askProvider.notifier).activate();
    }
    final chat = ref.read(askProvider);
    if (chat.loading || chat.welcomePending || chat.conversationId == null) {
      return;
    }
    setState(() => _sending = true);
    unawaited(_send(followUp.$1, followUp.$2));
  }

  Future<void> _send(String question, AskTopic topic) async {
    final sent = await ref
        .read(askProvider.notifier)
        .send(question, topic: topic, useMainAllowance: true);
    if (!mounted || _finishing) return;
    final reply = ref.read(askProvider).messages.lastOrNull;
    final gotReply =
        sent && reply != null && !reply.mine && reply.text.trim().isNotEmpty;
    setState(() {
      _sending = false;
      _replied = gotReply;
      _safetyReply = reply?.source == 'safety';
      _replyFailed = !gotReply;
    });
    if (gotReply && !_safetyReply) {
      _readTime = Timer(const Duration(seconds: 8), _finish);
    }
  }

  Future<void> _finish() async {
    if (!mounted || _finishing) return;
    _finishing = true;
    _readTime?.cancel();
    final user = ref.read(authProvider).user;
    if (user == null || user.id != widget.account.id) return;
    final prefs = ref.read(sharedPreferencesProvider);
    final key = openStartDoneKey(user.id);
    final first = prefs.getBool(key) != true;
    final openedKey = 'early_paywall_opened_${user.id}';
    final eligible = ref.read(authProvider).user?.earlyPaywall == true;
    if (first &&
        eligible &&
        !_safetyReply &&
        prefs.getBool(openedKey) != true &&
        ref.read(subscriptionProvider).value?.premium != true) {
      await prefs.setBool(openedKey, true);
      await prefs.setBool('early_paywall_pending_${user.id}', true);
      if (!mounted || ref.read(authProvider).user?.id != user.id) return;
      final paywall = OfferPaywallPage.open(
        context,
        _replied ? 'first' : 'first_skip',
      );
      unawaited(syncEarlyPaywall(ref, user));
      await paywall;
    }
    await prefs.setBool(key, true);
    if (mounted) widget.onDone();
  }

  @override
  void dispose() {
    _readTime?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).s;
    final current = ref.watch(decisionProvider);
    final answer = current.value?.answer;
    ref.watch(subscriptionProvider);
    if (_followUp != null) {
      final chat = ref.watch(askProvider);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _sendWhenReady();
      });
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) unawaited(_finish());
        },
        child: Scaffold(
          body: StarryBackground(
            child: SafeArea(
              child: Column(
                children: [
                  const Expanded(child: AbsorbPointer(child: AskScreen())),
                  if (_replyFailed || chat.loadFailed)
                    TextButton(
                      onPressed: () {
                        setState(() => _replyFailed = false);
                        if (chat.loadFailed) {
                          unawaited(ref.read(askProvider.notifier).load());
                        }
                        _sendWhenReady();
                      },
                      child: Text(s.retry),
                    ),
                  TextButton(
                    key: const ValueKey('open-app'),
                    onPressed: _finish,
                    child: Text(s.skipToToday),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (answer != null && !_newAnswer && !widget.account.earlyPaywall) {
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_finish()));
    }
    if (answer == null &&
        !current.isLoading &&
        !current.hasError &&
        current.value?.available == true) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) unawaited(_finish());
        },
        child: DecisionScreen(onAsking: () => _newAnswer = true),
      );
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_finish());
      },
      child: Scaffold(
        backgroundColor: Night.night950,
        body: StarryBackground(
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Column(
                children: [
                  const DhruvHeader(),
                  const SizedBox(height: 16),
                  Expanded(
                    child: answer == null
                        ? Center(
                            child: current.isLoading
                                ? const CircularProgressIndicator()
                                : TextButton(
                                    onPressed: () =>
                                        ref.invalidate(decisionProvider),
                                    child: Text(s.retry),
                                  ),
                          )
                        : AnswerView(
                            answer: answer,
                            locked: false,
                            arriving: _newAnswer,
                            openStart: true,
                            scrollFooter: true,
                            footer: _FollowUps(
                              answer: answer,
                              onPick: (question) {
                                final followUp = AskTopic(
                                  source: 'chart',
                                  label: answer.question.of(s.lang),
                                  note: answer.messages
                                      .map((line) => line.of(s.lang))
                                      .join(' '),
                                  starters: const [],
                                );
                                setState(
                                  () => _followUp = (question, followUp),
                                );
                              },
                            ),
                          ),
                  ),
                  TextButton(
                    key: const ValueKey('open-app'),
                    onPressed: _finish,
                    child: Text(s.skipToToday),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FollowUps extends ConsumerWidget {
  const _FollowUps({required this.answer, required this.onPick});
  final DecisionAnswer answer;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final questions = s.decisionFollowUps(answer.choice);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Text(
          s.askDhruvNext,
          style: const TextStyle(
            color: Night.muted,
            fontWeight: FontWeight.w700,
          ),
        ),
        for (final (i, question) in questions.indexed)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: OutlinedButton(
              key: ValueKey('follow-up-$i'),
              style: OutlinedButton.styleFrom(
                alignment: Alignment.centerLeft,
                backgroundColor: Night.surface,
                foregroundColor: Night.text,
                side: const BorderSide(color: Night.violet),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
              onPressed: () => onPick(question),
              child: Row(
                children: [
                  Expanded(child: Text(question)),
                  const Icon(
                    Icons.arrow_upward_rounded,
                    size: 18,
                    color: Night.cyan,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
