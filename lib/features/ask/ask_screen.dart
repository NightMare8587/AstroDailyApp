import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics.dart';
import '../../core/app_moments/app_moments.dart';
import '../../core/app_moments/moment_rules.dart';
import '../../core/discovery/discovery_rules.dart';
import '../../core/discovery/discovery_service.dart';
import '../../core/api/chat.dart';
import '../../core/i18n/strings.dart';
import '../../core/media/photo_picker.dart';
import '../../core/push/dhruv_push.dart';
import '../../core/state/ask.dart';
import '../../core/state/auth.dart';
import '../../core/state/billing.dart';
import '../../core/state/followups.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../../core/toast.dart';
import '../../core/voice/dhruv_voice.dart';
import '../auth/birth_details_page.dart';
import '../chart/match_page.dart';
import '../premium/paywall_page.dart';
import 'dhruv_avatar.dart';
import 'dhruv_chat_widgets.dart';
import 'followup_offer_card.dart';
import 'followups_page.dart';
import 'open_dhruv.dart';

class AskScreen extends ConsumerWidget {
  const AskScreen({
    super.key,
    this.active = true,
    this.openedPush,
    this.topic,
    this.onDismissTopic,
    this.liveReplyKey,
    this.onActivity,
    this.onPointer,
    this.onScrolling,
    this.onComposing,
    this.onSelecting,
  });

  final bool active;
  final DhruvPush? openedPush;
  final AskTopic? topic;
  final VoidCallback? onDismissTopic;
  final GlobalKey? liveReplyKey;
  final VoidCallback? onActivity;
  final ValueChanged<bool>? onPointer;
  final ValueChanged<bool>? onScrolling;
  final ValueChanged<bool>? onComposing;
  final ValueChanged<bool>? onSelecting;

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
              if (signedIn && ref.watch(followupsProvider.select((f) => f.hasAny)))
                IconButton(
                  key: const ValueKey('ask-followups'),
                  tooltip: s.followupsTitle,
                  icon: const Icon(Icons.event_note_outlined, color: Night.muted, size: 20),
                  onPressed: () => FollowupsPage.open(context),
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
          const SizedBox(height: 4),
          Expanded(
            child: signedIn
                ? _Chat(
                    active: active,
                    openedPush: openedPush,
                    topic: topic,
                    onDismissTopic: onDismissTopic,
                    liveReplyKey: liveReplyKey,
                    onActivity: onActivity,
                    onPointer: onPointer,
                    onScrolling: onScrolling,
                    onComposing: onComposing,
                    onSelecting: onSelecting,
                  )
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
  const _Chat({
    this.topic,
    this.active = true,
    this.openedPush,
    this.onDismissTopic,
    this.liveReplyKey,
    this.onActivity,
    this.onPointer,
    this.onScrolling,
    this.onComposing,
    this.onSelecting,
  });
  final AskTopic? topic;
  final bool active;
  final DhruvPush? openedPush;
  final VoidCallback? onDismissTopic;
  final GlobalKey? liveReplyKey;
  final VoidCallback? onActivity;
  final ValueChanged<bool>? onPointer;
  final ValueChanged<bool>? onScrolling;
  final ValueChanged<bool>? onComposing;
  final ValueChanged<bool>? onSelecting;

  @override
  ConsumerState<_Chat> createState() => _ChatState();
}

class _ChatState extends ConsumerState<_Chat> with WidgetsBindingObserver {
  final _text = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  final _openedMessage = GlobalKey();
  final _limitCard = GlobalKey();
  DhruvPush? _focusedPush;
  DhruvWelcome? _attemptedWelcome;
  ChatPhoto? _photo;
  bool _photoNotice = false;
  bool _topicSent = false;
  bool _chipSending = false;
  bool _listening = false;
  int _listenSession = 0;
  String _dictationPrefix = '';
  String? _speakingKey;
  DhruvVoice? _voice;
  static const _photoNoticeKey = 'photo_notice_seen';
  final _reviewTimers = <Timer>[]; // one per reply, so that every reply read is counted

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _focusedPush = widget.openedPush;
    _text.addListener(_onComposingChanged);
    _focus.addListener(_onComposingChanged);
    _positionChat();
  }

  bool _composing = false;

  void _onComposingChanged() {
    final composing = _focus.hasFocus || _text.text.isNotEmpty;
    if (composing != _composing) {
      _composing = composing;
      widget.onComposing?.call(composing);
    }
    widget.onActivity?.call();
  }

  @override
  void didChangeMetrics() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      unawaited(_cancelListening());
      unawaited(_stopSpeaking());
    }
  }

  @override
  void didUpdateWidget(covariant _Chat oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.topic != oldWidget.topic) _topicSent = false;
    if (oldWidget.active && !widget.active) {
      unawaited(_cancelListening());
      unawaited(_stopSpeaking());
    }
    if (widget.openedPush != oldWidget.openedPush) {
      _focusedPush = widget.openedPush;
      _positionChat();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _listenSession++;
    unawaited(_voice?.cancelListening());
    unawaited(_voice?.stopSpeaking());
    for (final t in _reviewTimers) {
      t.cancel();
    }
    _text.removeListener(_onComposingChanged);
    _focus.removeListener(_onComposingChanged);
    _text.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _stopListening() async {
    if (!_listening) return;
    if (mounted) setState(() => _listening = false);
    await _voice?.stopListening();
  }

  Future<void> _cancelListening() async {
    _listenSession++;
    if (!_listening) return;
    if (mounted) setState(() => _listening = false);
    await _voice?.cancelListening();
  }

  Future<void> _stopSpeaking() async {
    if (_speakingKey == null) return;
    if (mounted) setState(() => _speakingKey = null);
    await _voice?.stopSpeaking();
  }

  Future<void> _toggleMic() async {
    final voice = _voice;
    if (voice == null) return;
    if (_listening) {
      await _stopListening();
      return;
    }
    final lang = ref.read(settingsProvider).lang;
    final s = ref.read(settingsProvider).s;
    final toaster = ref.read(toasterProvider);
    ref.read(analyticsProvider).event(AnalyticsEvent.dhruvMicTap, {'lang': lang});
    unawaited(ref.read(discoveryProvider.notifier).markOpened(DiscoveryFeature.dhruvVoice));
    await _stopSpeaking();
    final session = ++_listenSession;
    _dictationPrefix = _text.text;
    final outcome = await voice.startListening(
      lang: lang,
      onResult: (recognized, isFinal) {
        if (!mounted || session != _listenSession) return;
        final trimmed = recognized.trim();
        if (trimmed.isNotEmpty) {
          final sep = _dictationPrefix.isNotEmpty &&
                  !_dictationPrefix.endsWith(' ') &&
                  !_dictationPrefix.endsWith('\n')
              ? ' '
              : '';
          final combined = '$_dictationPrefix$sep$trimmed';
          _text.value = TextEditingValue(
            text: combined,
            selection: TextSelection.collapsed(offset: combined.length),
          );
        }
        if (isFinal && _listening) {
          setState(() => _listening = false);
        }
      },
      onStatus: (status) {
        if (!mounted || session != _listenSession) return;
        setState(() => _listening = false);
        final msg = ref.read(settingsProvider).s;
        if (status == 'denied') {
          toaster.info(msg.voiceMicDenied, key: const ValueKey('voice-mic-denied'), duration: const Duration(seconds: 6));
        } else if (status == 'unavailable') {
          toaster.info(msg.voiceNoRecognizer, key: const ValueKey('voice-no-recognizer'), duration: const Duration(seconds: 6));
        } else if (status == 'error') {
          toaster.info(msg.voiceFailed, key: const ValueKey('voice-failed'));
        }
      },
    );
    if (!mounted || session != _listenSession) return;
    switch (outcome) {
      case VoiceListenOutcome.listening:
        ref.read(analyticsProvider).event(AnalyticsEvent.dhruvMicPermission, {'granted': 1});
        setState(() => _listening = true);
      case VoiceListenOutcome.denied:
        ref.read(analyticsProvider).event(AnalyticsEvent.dhruvMicPermission, {'granted': 0});
        toaster.info(s.voiceMicDenied, key: const ValueKey('voice-mic-denied'), duration: const Duration(seconds: 6));
      case VoiceListenOutcome.unavailable:
        toaster.info(s.voiceNoRecognizer, key: const ValueKey('voice-no-recognizer'), duration: const Duration(seconds: 6));
      case VoiceListenOutcome.error:
        toaster.info(s.voiceFailed, key: const ValueKey('voice-failed'));
    }
  }

  Future<void> _toggleSpeak(String replyId, String text) async {
    final voice = _voice;
    if (voice == null) return;
    if (ref.read(isPremiumProvider) != true) {
      PaywallPage.open(context, 'ask_voice');
      return;
    }
    final lang = ref.read(settingsProvider).lang;
    final s = ref.read(settingsProvider).s;
    final toaster = ref.read(toasterProvider);
    if (_speakingKey == replyId) {
      ref.read(analyticsProvider).event(AnalyticsEvent.dhruvSpeakTap, {'action': 'stop', 'lang': lang});
      await _stopSpeaking();
      return;
    }
    ref.read(analyticsProvider).event(AnalyticsEvent.dhruvSpeakTap, {'action': 'start', 'lang': lang});
    await _cancelListening();
    setState(() => _speakingKey = replyId);
    final outcome = await voice.speak(
      text,
      lang: lang,
      id: replyId,
      onDone: (doneId) {
        if (mounted && _speakingKey == doneId) {
          setState(() => _speakingKey = null);
        }
      },
    );
    if (!mounted) return;
    if (outcome != VoiceSpeakOutcome.speaking) {
      if (_speakingKey == replyId) setState(() => _speakingKey = null);
      toaster.info(s.voiceNoTts, key: const ValueKey('voice-no-tts'), duration: const Duration(seconds: 6));
    }
  }

  void _positionChat() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_openedMessage.currentContext case final target?) {
        Scrollable.ensureVisible(target, alignment: .2);
      } else {
        _jumpToEnd();
      }
    });
  }

  /// The length of a long chat is only estimated until its last rows are built, so one jump can stop short of the end.
  void _jumpToEnd([int more = 8]) {
    if (!_scroll.hasClients) return;
    final end = _scroll.position.maxScrollExtent;
    if (_scroll.position.pixels == end) {
      _keepReplyAboveLimit();
      return;
    }
    _scroll.jumpTo(end);
    if (more == 0) {
      _keepReplyAboveLimit();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients && _scroll.position.pixels == end) _jumpToEnd(more - 1);
    });
  }

  /// Leave room for the end of Dhruv's reply when enlarged text makes the limit card tall.
  void _keepReplyAboveLimit() {
    final card = _limitCard.currentContext?.findRenderObject();
    if (card is! RenderBox || !card.hasSize) return;
    final position = _scroll.position;
    final replySpace = MediaQuery.textScalerOf(context).scale(32);
    if (card.size.height + replySpace <= position.viewportDimension) return;
    final viewport = RenderAbstractViewport.of(card);
    final top = viewport.getOffsetToReveal(card, 0).offset;
    _scroll.jumpTo((top - replySpace).clamp(position.minScrollExtent, position.maxScrollExtent));
  }

  /// Waits for the answer to be read before the rating moment, and never asks while a limit is showing, while the
  /// next question is being typed, or after the person has moved elsewhere.
  void _askForReviewLater() {
    _reviewTimers.removeWhere((t) => !t.isActive);
    _reviewTimers.add(Timer(const Duration(seconds: 8), () {
      if (!mounted) return;
      final st = ref.read(askProvider);
      final blocked = !widget.active ||
          st.sending ||
          st.remaining == 0 ||
          _text.text.isNotEmpty ||
          ModalRoute.of(context)?.isCurrent == false;
      unawaited(ref.read(appMomentsProvider.notifier).triggerReview(ReviewTrigger.dhruvReplyRead, blocked: blocked));
    }));
  }

  Future<void> _pickPhoto() async {
    final s = ref.read(settingsProvider).s;
    final source = await showModalBottomSheet<PhotoSource>(
      context: context,
      backgroundColor: Night.dusk,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              key: const ValueKey('ask-photo-camera'),
              leading: const Icon(Icons.photo_camera_outlined, color: Night.text),
              title: Text(s.photoCamera, style: const TextStyle(fontWeight: FontWeight.w600)),
              onTap: () => Navigator.pop(sheetContext, PhotoSource.camera),
            ),
            ListTile(
              key: const ValueKey('ask-photo-gallery'),
              leading: const Icon(Icons.photo_library_outlined, color: Night.text),
              title: Text(s.photoGallery, style: const TextStyle(fontWeight: FontWeight.w600)),
              onTap: () => Navigator.pop(sheetContext, PhotoSource.gallery),
            ),
          ]),
        ),
      ),
    );
    if (source == null || !mounted) return;
    try {
      final photo = await ref.read(photoPickerProvider).pick(source);
      if (!mounted || photo == null) return;
      unawaited(ref.read(discoveryProvider.notifier).markOpened(DiscoveryFeature.dhruvPhoto));
      final seen = ref.read(sharedPreferencesProvider).getBool(_photoNoticeKey) == true;
      setState(() {
        _photo = photo;
        _photoNotice = _photoNotice || !seen;
      });
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.photoFailed)));
    }
  }

  Future<void> _send(String text) async {
    await _cancelListening();
    final t = text.trim();
    final photo = _photo;
    final state = ref.read(askProvider);
    if ((t.isEmpty && photo == null) || state.sending || state.welcomePending) return;
    if (_focusedPush != null || state.welcome != null) {
      setState(() {
        _focusedPush = null;
        _attemptedWelcome = state.welcome;
      });
    }
    _text.clear();
    if (photo != null) {
      setState(() {
        _photo = null;
        _photoNotice = false;
      });
    }
    final topic = widget.topic;
    final ok = await ref.read(askProvider.notifier).send(t, topic: topic, photo: photo);
    if (ok) {
      if (mounted && topic != null && widget.topic == topic) setState(() => _topicSent = true);
      if (photo != null) {
        await ref.read(sharedPreferencesProvider).setBool(_photoNoticeKey, true);
      }
      if (mounted) _askForReviewLater();
    }
    if (!ok && mounted && widget.topic == topic) {
      if (_text.text.isEmpty) _text.text = text; // put it back so it can be sent again
      if (photo != null && _photo == null) {
        setState(() {
          _photo = photo;
          _photoNotice = ref.read(sharedPreferencesProvider).getBool(_photoNoticeKey) != true;
        });
      }
    }
  }

  /// The tapped answer goes out as a normal message, never about a screen: only then is it a reply to what Dhruv asked.
  /// A draft or a photo waiting in the composer stays there.
  Future<void> _sendReplyChip(String chip) async {
    final st = ref.read(askProvider);
    if (_chipSending || st.sending || st.welcomePending) return;
    _chipSending = true;
    try {
      final push = widget.openedPush;
      final type = push != null && push.body == st.messages.lastOrNull?.text ? push.type : null;
      ref.read(analyticsProvider).event(AnalyticsEvent.dhruvReplyChipTap, type == null ? null : {'type': type});
      if (widget.topic != null) widget.onDismissTopic?.call();
      if (_focusedPush != null) setState(() => _focusedPush = null);
      await _cancelListening();
      if (!mounted) return;
      if (await ref.read(askProvider.notifier).send(chip) && mounted) _askForReviewLater();
    } finally {
      _chipSending = false;
    }
  }

  String _displayText(String raw, Strings s) =>
      raw.startsWith('[photo]') ? '${s.photoSent}${raw.substring(7)}' : raw;

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).s;
    final st = ref.watch(askProvider);
    final voice = _voice = ref.watch(dhruvVoiceProvider);
    ref.listen(askProvider.select((a) => (a.messages, a.sending, a.welcomePending, a.remaining, a.problem, a.topicRemaining, a.topicProblem, a.resetTimes, a.messages.isEmpty ? 0 : a.messages.last.text.length)), (_, _) => _positionChat());
    ref.listen(followupsProvider.select((f) => (f.chatOffer?.id, f.problem)), (_, _) => _positionChat());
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
    // An answer to a message Dhruv started may be free whatever was left before. While it is on its way, too.
    final mayReply = st.sending || st.mayReplyFree(ref.read(askClockProvider)());
    final mainCapped = !mayReply && (st.resetTimes.main != null || st.problem == AskProblem.limit || st.remaining == 0);
    final capped = topic == null ? mainCapped : resetAt != null || activeProblem == AskProblem.limit || remaining == 0;
    final newest = st.messages.lastOrNull;
    final replyChips = newest == null || newest.mine || st.sending || st.welcomePending || mainCapped ? const <String>[] : newest.chips;
    final dhruvFreeCap = capped && newest?.source != 'safety' && ref.watch(isPremiumProvider) == false;
    final retryTime = formatDhruvReset(s, resetAt, ref.read(askClockProvider)());
    final limitLine = capped && (!dhruvFreeCap || st.limitKind == null) ? (retryTime == null ? s.dhruvLater : s.dhruvAfter(retryTime)) : null;
    final welcome = st.welcome;
    final showChips = topic == null && welcome != null && replyChips.isEmpty &&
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
    final keyboardOpen = View.of(context).viewInsets.bottom > 0;
    return Column(children: [
      Expanded(
        child: topic == null && st.messages.isEmpty && !st.sending && !capped
            ? _Suggestions(onPick: _send)
            : _messages(st, limitLine: limitLine, replyChips: replyChips,
                limitCard: dhruvFreeCap && st.limitKind != null
                    ? DhruvLimitBar(retryTime: retryTime, limitKind: st.limitKind) : null),
      ),
      if (problem != null && !capped)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(problem, key: const ValueKey('ask-problem'), style: const TextStyle(color: Night.rose, fontSize: 13)),
        ),
      // Premium only hears about its limit when it is close.
      // The server sends a large number where there is no daily limit: never shown.
      if (remaining != null && remaining > 0 && remaining < 500 && !capped && (remaining <= 5 || ref.watch(isPremiumProvider) != true))
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(s.askLeft(remaining, free: ref.watch(isPremiumProvider) != true), key: const ValueKey('ask-left'), style: const TextStyle(color: Night.muted, fontSize: 12)),
        ),
      if (topic != null) ...[
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: DhruvTopicTag(label: s.askAboutChip(topic.label), onDismiss: widget.onDismissTopic),
        ),
        if (!capped && !st.sending && !st.welcomePending && !_topicSent && !keyboardOpen && topic.starters.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: DhruvSuggestions(
              key: ObjectKey(topic),
              chips: topic.starters,
              chipKeyPrefix: 'ask-suggestion',
              compact: true,
              onPick: (index) => _send(topic.starters[index]),
            ),
          ),
      ],
      if (showChips)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: DhruvSuggestions(
            chips: welcome.chips,
            onPick: (index) {
              ref.read(analyticsProvider).event(AnalyticsEvent.dhruvChipTap, {'index': index});
              _send(welcome.chips[index]);
            },
          ),
        ),
      if (dhruvFreeCap && st.limitKind == null)
        DhruvLimitBar(retryTime: retryTime),
      if (st.action == 'open_match')
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const ValueKey('ask-action-open-match'),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MatchPage())),
              icon: const Icon(Icons.favorite_rounded, size: 16, color: Night.rose),
              label: Text(s.openCompatibility),
              style: OutlinedButton.styleFrom(
                foregroundColor: Night.text,
                side: const BorderSide(color: Night.line),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
              ),
            ),
          ),
        ),
      if (_photo != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Column(
            key: const ValueKey('ask-photo-preview'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(
                    _photo!.bytes,
                    key: const ValueKey('ask-photo-thumb'),
                    width: 56,
                    height: 56,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                  ),
                ),
                const Spacer(),
                IconButton(
                  key: const ValueKey('ask-photo-remove'),
                  tooltip: s.photoRemove,
                  icon: const Icon(Icons.close_rounded, size: 20, color: Night.muted),
                  onPressed: () => setState(() {
                    _photo = null;
                    _photoNotice = false;
                  }),
                ),
              ]),
              if (_photoNotice)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    s.photoNotice,
                    key: const ValueKey('ask-photo-notice'),
                    style: const TextStyle(color: Night.muted, fontSize: 11.5, height: 1.35),
                  ),
                ),
            ],
          ),
        ),
      if (!capped)
        Padding(
          // Keyed: the rows above come and go (the chips hide when the keyboard opens), and without a key the
          // field is rebuilt from scratch, loses focus and the keyboard closes at once.
          key: const ValueKey('ask-composer'),
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(children: [
            Expanded(
              child: TextField(
                key: const ValueKey('ask-input'),
                controller: _text,
                focusNode: _focus,
                style: Theme.of(context).textTheme.bodyMedium,
                enabled: !st.welcomePending,
                minLines: 1,
                maxLines: 4,
                maxLength: 1000,
                buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: _listening ? s.voiceListening : s.askHint,
                  hintMaxLines: 1,
                  hintStyle: TextStyle(color: _listening ? Night.violet : Night.muted.withValues(alpha: .55)),
                  filled: true,
                  fillColor: Night.surface,
                  isDense: true,
                  contentPadding: EdgeInsets.fromLTRB(0, 9, voice != null ? 4 : 14, 9),
                  prefixIcon: IconButton(
                    key: const ValueKey('ask-attach'),
                    tooltip: s.photoAttach,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                    onPressed: st.sending || st.welcomePending ? null : _pickPhoto,
                    icon: const Icon(Icons.add_photo_alternate_outlined, color: Night.muted, size: 21),
                  ),
                  prefixIconConstraints: const BoxConstraints(minWidth: 42, minHeight: 40),
                  suffixIcon: voice == null
                      ? null
                      : IconButton(
                          key: const ValueKey('ask-mic'),
                          tooltip: _listening ? s.voiceMicStop : s.voiceMic,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                          onPressed: st.sending || st.welcomePending ? null : _toggleMic,
                          icon: Icon(
                            _listening ? Icons.stop_circle_rounded : Icons.mic_none_rounded,
                            color: _listening ? Night.rose : Night.muted,
                            size: 21,
                          ),
                        ),
                  suffixIconConstraints: voice == null ? null : const BoxConstraints(minWidth: 42, minHeight: 40),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: Night.line)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: Night.line)),
                ),
                onSubmitted: _send,
              ),
            ),
            const SizedBox(width: 6),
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
    ]);
  }

  Widget _messages(AskState st, {required String? limitLine, required List<String> replyChips, Widget? limitCard}) {
    final s = ref.watch(settingsProvider).s;
    // Dhruv's own question comes first: an open offer waits while the newest message has answers to tap.
    final asking = st.messages.lastOrNull?.chips.isNotEmpty ?? false;
    final offer = asking || st.sending || st.welcomePending ? null : ref.watch(followupsProvider.select((f) => f.chatOffer));
    if (offer != null && widget.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(followupsProvider.notifier).shown(offer.id);
      });
    }
    final welcome = st.welcome;
    final welcomeIndex = st.messages.indexWhere((m) => !m.mine && m.text == welcome?.message);
    final push = _focusedPush;
    final openedIndex = push != null && push.conversationId == st.conversationId
        ? st.messages.lastIndexWhere((m) => !m.mine && m.text == push.body)
        : -1;
    final rows = <Widget>[
      _Disclaimer(s: s),
      for (var i = 0; i < st.messages.length; i++) ...[
        if (i > 0 && i == st.earlierMessageCount)
          DhruvEarlierChatDivider(label: s.dhruvEarlierChat),
        if (!st.welcomePending || i != welcomeIndex)
          () {
            final replyText = _displayText(st.messages[i].text, s);
            final speakId = 'reply-$i';
            final reportable = !st.sending || i < st.messages.length - 1;
            return _Bubble(
              key: widget.liveReplyKey != null &&
                      i == st.messages.length - 1 &&
                      !st.messages[i].mine
                  ? widget.liveReplyKey
                  : (i == openedIndex ? _openedMessage : null),
              highlighted: i == openedIndex,
              reportable: reportable,
              conversationId: st.conversationId,
              text: replyText,
              mine: st.messages[i].mine,
              speaking: _speakingKey == speakId,
              speakKey: ValueKey('dhruv-speak-$i'),
              speakTooltip: _speakingKey == speakId ? s.voiceStop : s.voiceSpeak,
              onSpeak: _voice != null && !st.messages[i].mine && reportable
                  ? () => _toggleSpeak(speakId, replyText)
                  : null,
              onSelecting: widget.onSelecting,
            );
          }(),
      ],
      if (st.welcomePending && widget.active)
        DhruvTyping(label: s.askThinking, onEnd: () => ref.read(askProvider.notifier).revealWelcome()),
      if (st.sending && (st.messages.isEmpty || st.messages.last.mine)) const _Typing(),
      if (replyChips.isNotEmpty) DhruvReplyChips(chips: replyChips, onPick: _sendReplyChip),
      if (offer != null) FollowupOfferCard(offer, key: ValueKey('chat-offer-${offer.id}'), onSeeList: () => FollowupsPage.open(context)),
      if (limitLine != null) _Bubble(key: const ValueKey('ask-problem'), text: limitLine, mine: false),
      if (limitCard != null) KeyedSubtree(key: _limitCard, child: limitCard),
    ];
    final list = ListView(
      controller: _scroll,
      padding: const EdgeInsets.only(bottom: 4),
      // Build all rows for an opened push so an older message can be scrolled into view.
      children: openedIndex < 0 ? rows : [Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows)],
    );
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n is ScrollStartNotification) {
          widget.onScrolling?.call(true);
          widget.onActivity?.call();
        } else if (n is ScrollUpdateNotification || n is OverscrollNotification) {
          widget.onActivity?.call();
        } else if (n is ScrollEndNotification) {
          widget.onScrolling?.call(false);
          widget.onActivity?.call();
        }
        return false;
      },
      child: Listener(
        onPointerDown: (_) {
          widget.onPointer?.call(true);
          widget.onActivity?.call();
        },
        onPointerMove: (_) => widget.onActivity?.call(),
        onPointerUp: (_) {
          widget.onPointer?.call(false);
          widget.onActivity?.call();
        },
        onPointerCancel: (_) {
          widget.onPointer?.call(false);
          widget.onActivity?.call();
        },
        child: list,
      ),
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
      _Disclaimer(s: s),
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


class _Disclaimer extends StatelessWidget {
  const _Disclaimer({required this.s});
  final Strings s;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          s.askDisclaimer,
          key: const ValueKey('ask-disclaimer'),
          textAlign: TextAlign.center,
          style: TextStyle(color: Night.muted.withValues(alpha: .7), fontSize: 11, height: 1.35),
        ),
      );
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    super.key,
    required this.text,
    required this.mine,
    this.highlighted = false,
    this.reportable = false,
    this.conversationId,
    this.speaking = false,
    this.speakKey,
    this.speakTooltip,
    this.onSpeak,
    this.onSelecting,
  });
  final String text;
  final bool mine, highlighted, reportable, speaking;
  final String? conversationId, speakTooltip;
  final Key? speakKey;
  final VoidCallback? onSpeak;
  final ValueChanged<bool>? onSelecting;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width * .78;
    final body = !mine && reportable
        ? ReportableDhruvText(
            text,
            conversationId: conversationId,
            onSelecting: onSelecting,
          )
        : SelectableText(
            text,
            style: TextStyle(height: 1.5, color: mine ? Colors.white : null),
            onSelectionChanged: (selection, cause) =>
                onSelecting?.call(!selection.isCollapsed),
          );
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: width),
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: mine ? Night.chatMine : Night.surface,
          borderRadius: BorderRadius.circular(16),
          border: mine ? null : Border.all(color: highlighted ? Night.violet : Night.line),
        ),
        child: onSpeak == null
            ? body
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  body,
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      key: speakKey,
                      tooltip: speakTooltip,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 28),
                      style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                      onPressed: onSpeak,
                      icon: Icon(
                        speaking ? Icons.stop_circle_outlined : Icons.volume_up_outlined,
                        size: 18,
                        color: speaking ? Night.violet : Night.muted,
                      ),
                    ),
                  ),
                ],
              ),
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
