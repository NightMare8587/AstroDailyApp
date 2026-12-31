import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics.dart';
import '../../core/api/decision.dart';
import '../../core/billing/clip_cache.dart';
import '../../core/state/auth.dart';
import '../../core/state/decision.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../ask/dhruv_avatar.dart';
import '../premium/purchase.dart';
import '../today/ask_bar.dart';
import 'account_button.dart';
import 'answer_screen.dart';
import 'decision_screen.dart';
import 'decision_button.dart';
import 'hard_paywall_page.dart';

/// All a locked account can open, in place of the app: pick a decision, read Dhruv's answer, then the paywall. The tabs
/// are not built at all, so no notification, widget or link can reach them.
class DecisionFlow extends ConsumerStatefulWidget {
  const DecisionFlow({super.key});

  @override
  ConsumerState<DecisionFlow> createState() => _DecisionFlowState();
}

class _DecisionFlowState extends ConsumerState<DecisionFlow> {
  bool _new = false; // asked just now, so the answer arrives like a chat
  bool _back = false; // has been to the paywall and come back

  @override
  void initState() {
    super.initState();
    // Paid just before the app closed: unlock now, not only when a paywall opens.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(authProvider).locked) unawaited(recoverPurchases(ref));
    });
    // The paywall comes after the answer: fetch its clip while the answer is being read.
    var fetched = false;
    ref.listenManual(decisionProvider, fireImmediately: true, (_, next) {
      if (fetched || next.value?.answer == null || !ref.read(authProvider).locked) return;
      fetched = true;
      unawaited(_fetchClip());
    });
    // Opened again with an answer already there: ask about notifications once, or renew the address they go to.
    var asked = false;
    ref.listenManual(decisionProvider, fireImmediately: true, (_, next) {
      if (asked || _new || next.isLoading || next.value?.answer == null || !ref.read(authProvider).locked) return;
      asked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(askForPushOnce(ref, quickAsk: true));
      });
    });
  }

  Future<void> _fetchClip() async {
    final cache = ref.read(clipCacheProvider);
    if (cache == null) return;
    try {
      final clip = (await ref.read(apiClientProvider).plans()).clip;
      if (clip != null) await cache.save(clip.url);
    } catch (_) {} // the paywall streams it instead
  }

  Future<void> _paywall(DecisionAnswer answer) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HardPaywallPage(choice: answer.choice)));
    if (!mounted || !ref.read(authProvider).locked) return;
    setState(() => _back = true);
    // The one message a locked account gets is about these dates. Asked only now, so it interrupts nothing.
    unawaited(askForPushOnce(ref, quickAsk: true));
  }

  Future<void> _fromPush(String action, String? campaign) async {
    ref.read(analyticsProvider).event(AnalyticsEvent.pushOpen, {'action': action, 'campaign': ?campaign});
    if (action != 'premium') return; // anything else just lands on the answer
    try {
      final answer = (await ref.read(decisionProvider.future)).answer;
      if (answer == null || !mounted || !ref.read(authProvider).locked) return;
      if (ModalRoute.of(context)?.isCurrent ?? false) await _paywall(answer);
    } catch (_) {} // the screen underneath already says it could not load
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(pushTapsProvider, (_, next) => next.whenData((tap) => unawaited(_fromPush(tap.$2.action, tap.$2.campaign))));
    final s = ref.watch(settingsProvider).s;
    final locked = ref.watch(authProvider.select((a) => a.locked));
    final decision = ref.watch(decisionProvider);
    final answer = decision.value?.answer;
    if (answer == null) {
      if (!decision.isLoading && !decision.hasError) return DecisionScreen(onAsking: () => _new = true);
      return Scaffold(
        backgroundColor: Night.night950,
        body: StarryBackground(
          child: SafeArea(
            child: Stack(children: [
              Center(
                child: decision.isLoading
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                    : Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(s.decFailed, key: const ValueKey('decision-error'), textAlign: TextAlign.center, style: const TextStyle(color: Night.muted)),
                        TextButton(key: const ValueKey('decision-retry'), onPressed: () => ref.invalidate(decisionProvider), child: Text(s.retry)),
                      ]),
              ),
              if (locked) const Positioned(top: 16, right: 8, child: AccountButton()),
            ]),
          ),
        ),
      );
    }
    void open() => unawaited(_paywall(answer));
    return Scaffold(
      backgroundColor: Night.night950,
      body: StarryBackground(
        child: SafeArea(
          bottom: !(locked && (_back || !_new)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // Her name and the icon share a row: very large text would push the answer off a small phone.
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.5,
                child: Row(children: [
                  const Expanded(child: DhruvHeader()),
                  if (locked) const AccountButton(),
                ]),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: AnswerView(
                  key: const ValueKey('answer'),
                  answer: answer,
                  locked: locked,
                  arriving: _new,
                  onLockedTap: open,
                  footer: locked
                      ? DecisionButton(key: const ValueKey('see-dates'), label: s.decSeeDates, onTap: () {
                          ref.read(analyticsProvider).event(AnalyticsEvent.decisionDatesTap, {'choice': answer.choice});
                          open();
                        })
                      : DecisionButton(key: const ValueKey('open-app'), label: s.continueLabel, onTap: () => ref.read(showDatesProvider.notifier).set(false)),
                ),
              ),
            ]),
          ),
        ),
      ),
      bottomNavigationBar: locked && (_back || !_new) ? _LockedBar(onTap: open) : null,
    );
  }
}

/// The ask bar and the tabs as they look in the app. Every one of them opens the paywall.
class _LockedBar extends ConsumerWidget {
  const _LockedBar({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final tabs = [
      (const Icon(Icons.auto_awesome_rounded, size: 22, color: Night.muted), s.today),
      (const Icon(Icons.grid_view_rounded, size: 22, color: Night.muted), s.chart),
      (const DhruvAvatar(size: 22), s.dhruv),
      (const Icon(Icons.headphones_rounded, size: 22, color: Night.muted), s.sounds),
      (const Icon(Icons.person_outline_rounded, size: 22, color: Night.muted), s.me),
    ];
    return Container(
      decoration: const BoxDecoration(color: Color(0xF207061A), border: Border(top: BorderSide(color: Night.line))),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          AskBar(hint: s.askAnything, onTap: onTap),
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 11),
            child: Row(children: [
              for (final (i, (icon, label)) in tabs.indexed)
                Expanded(
                  child: Semantics(
                    button: true,
                    label: label,
                    child: InkWell(
                      key: ValueKey('locked-tab-$i'),
                      onTap: onTap,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        icon,
                        const SizedBox(height: 2),
                        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, height: 1.3, fontWeight: FontWeight.w500, color: Night.muted)),
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}
