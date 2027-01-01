import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/state/ask.dart';
import '../core/theme/starry_background.dart';
import '../core/theme/tokens.dart';
import '../features/ask/ask_screen.dart';
import 'paywall_route.dart';
import 'session.dart';

/// PREVIEW ONLY. The one live reply from Dhruv, on the app's own chat screen. The paywall opens by itself once it has
/// had time to be read, or on the first tap.
class PreviewReply extends ConsumerStatefulWidget {
  const PreviewReply({super.key});
  static const readFor = Duration(seconds: 8);

  @override
  ConsumerState<PreviewReply> createState() => _PreviewReplyState();
}

class _PreviewReplyState extends ConsumerState<PreviewReply> {
  Timer? _timer;
  var _sent = false;
  var _opened = false;

  void _send() {
    final ask = ref.read(askProvider);
    final question = ref.read(previewSessionProvider).question;
    if (_sent || ask.loading || ask.conversationId == null || question == null) return;
    _sent = true;
    unawaited(ref.read(askProvider.notifier).send(question).then((_) {
      if (mounted) _timer = Timer(PreviewReply.readFor, _paywall);
    }));
  }

  Future<void> _paywall() async {
    if (_opened || !mounted) return;
    _opened = true;
    _timer?.cancel();
    final session = ref.read(previewSessionProvider);
    await PreviewPaywallRoute.open(context, 'first');
    if (session.stage == Stage.reply) session.go(session.trialAd && !session.premium ? Stage.locked : Stage.app);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(askProvider.select((a) => (a.loading, a.conversationId)));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(askProvider.notifier).activate(); // as the app's tabs do when the chat is first opened
      _send();
    });
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _paywall();
      },
      child: Scaffold(
        backgroundColor: Night.night950,
        body: StarryBackground(
          child: GestureDetector(
            key: const ValueKey('reply-continue'),
            behavior: HitTestBehavior.opaque,
            onTap: _paywall,
            child: const AbsorbPointer(child: Padding(padding: EdgeInsets.only(bottom: 8), child: AskScreen())),
          ),
        ),
      ),
    );
  }
}
