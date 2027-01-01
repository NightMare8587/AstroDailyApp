import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics.dart';
import '../api/api_client.dart';
import '../api/chat.dart';
import 'auth.dart';
import 'billing.dart';
import 'followups.dart';
import 'providers.dart';

enum AskProblem { limit, rate, down, other }

typedef AskResetTimes = ({DateTime? main, DateTime? topic});

final askClockProvider = Provider<DateTime Function()>((_) => DateTime.now);

class AskState {
  const AskState({
    this.loading = true,
    this.loadFailed = false,
    this.needsBirth = false,
    this.messages = const [],
    this.earlierMessageCount = 0,
    this.sending = false,
    this.problem,
    this.remaining,
    this.topicProblem,
    this.topicRemaining,
    this.resetTimes = (main: null, topic: null),
    this.welcome,
    this.conversationId,
    this.welcomePending = false,
    this.action,
    this.refusedReminder,
    this.limitKind,
  });

  final bool loading, loadFailed, needsBirth, sending, welcomePending;
  final List<ChatMessage> messages;
  final int earlierMessageCount;
  final AskProblem? problem, topicProblem;
  final int? remaining, topicRemaining;
  final AskResetTimes resetTimes;
  final DhruvWelcome? welcome;
  final String? conversationId;
  final String? limitKind;
  final String? action; // optional action from the latest reply, e.g. "open_match"
  final DateTime? refusedReminder; // when the message was written whose reply the server did not take for free

  static const _freeReplyFor = Duration(hours: 48);

  /// The first reply to a message Dhruv started does not use the allowance. The server decides, so until it has refused
  /// this one, a limit remembered from before must not stand in the way.
  bool mayReplyFree(DateTime now) {
    final newest = messages.lastOrNull;
    final at = newest?.createdAt;
    return newest?.source == 'reminder' && at != null && at != refusedReminder && now.difference(at) < _freeReplyFor;
  }

  AskState copyWith({
    bool? loading,
    bool? loadFailed,
    bool? needsBirth,
    List<ChatMessage>? messages,
    int? earlierMessageCount,
    bool? sending,
    AskProblem? problem,
    bool clearProblem = false,
    int? remaining,
    bool clearRemaining = false,
    AskProblem? topicProblem,
    bool clearTopicProblem = false,
    int? topicRemaining,
    bool clearTopicRemaining = false,
    AskResetTimes? resetTimes,
    DhruvWelcome? welcome,
    bool? welcomePending,
    bool clearWelcome = false,
    String? conversationId,
    String? action,
    bool clearAction = false,
    DateTime? refusedReminder,
    String? limitKind,
    bool clearLimitKind = false,
  }) => AskState(
    loading: loading ?? this.loading,
    loadFailed: loadFailed ?? this.loadFailed,
    needsBirth: needsBirth ?? this.needsBirth,
    messages: messages ?? this.messages,
    earlierMessageCount: earlierMessageCount ?? this.earlierMessageCount,
    sending: sending ?? this.sending,
    problem: clearProblem ? null : (problem ?? this.problem),
    remaining: clearRemaining ? null : (remaining ?? this.remaining),
    topicProblem: clearTopicProblem
        ? null
        : (topicProblem ?? this.topicProblem),
    topicRemaining: clearTopicRemaining
        ? null
        : (topicRemaining ?? this.topicRemaining),
    resetTimes: resetTimes ?? this.resetTimes,
    welcome: clearWelcome ? null : (welcome ?? this.welcome),
    welcomePending: welcomePending ?? this.welcomePending,
    conversationId: conversationId ?? this.conversationId,
    action: clearAction ? null : (action ?? this.action),
    refusedReminder: refusedReminder ?? this.refusedReminder,
    limitKind: clearLimitKind ? null : limitKind ?? this.limitKind,
  );
}

/// The Dhruv conversation warms up after consent. Its two allowances are tracked separately.
class AskController extends Notifier<AskState> {
  String? _id;
  ChatHistory? _previous;
  int _refresh = 0;
  String? _seenKey;
  String? _resetKey;
  Timer? _resetTimer;
  String? _reloadTarget;
  bool _active = false;
  bool _legacy = false;
  bool _mutating = false;
  int _generation = 0;

  @override
  AskState build() {
    final generation = ++_generation;
    _id = null;
    _previous = null;
    _seenKey = null;
    _resetKey = null;
    _resetTimer?.cancel();
    ref.onDispose(() => _resetTimer?.cancel());
    _reloadTarget = null;
    _active = false;
    _legacy = false;
    _mutating = false;
    final user = ref.watch(
      authProvider.select((a) => a.user?.consented == true ? a.user?.id : null),
    );
    if (user != null) {
      _seenKey = 'dhruv_welcome_seen:$user';
      _resetKey = 'dhruv_reply_reset:$user';
      ref.listen(isPremiumProvider, (previous, premium) {
        if (previous != false || premium != true) return;
        // The subscription can be observed while the paywall is rebuilding.
        Future.microtask(() {
          if (!_current(generation) || ref.read(isPremiumProvider) != true) {
            return;
          }
          _resetTimer?.cancel();
          _saveReset(false, null);
          _saveReset(true, null);
          _saveLimitKind(null);
          state = state.copyWith(
            resetTimes: (main: null, topic: null),
            clearRemaining: true,
            clearTopicRemaining: true,
            clearLimitKind: true,
            clearProblem: state.problem == AskProblem.limit,
            clearTopicProblem: state.topicProblem == AskProblem.limit,
          );
        });
      });
      Future.microtask(() {
        if (_current(generation)) {
          expireReplyLimits();
          unawaited(load());
        }
      });
    }
    return AskState(
      loading: user != null,
      resetTimes: user == null ? (main: null, topic: null) : _readResetTimes(),
      limitKind: _readLimitKind(),
    );
  }

  ApiClient get _api => ref.read(apiClientProvider);
  bool _current(int generation) => ref.mounted && _generation == generation;

  AskResetTimes _readResetTimes() {
    final key = _resetKey;
    if (key == null) return (main: null, topic: null);
    final prefs = ref.read(sharedPreferencesProvider);
    DateTime? read(String scope) {
      final milliseconds = prefs.getInt('$key:$scope');
      return milliseconds == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(milliseconds);
    }

    return (main: read('main'), topic: read('topic'));
  }

  String? _readLimitKind() {
    final key = _resetKey;
    if (key == null) return null;
    return ref.read(sharedPreferencesProvider).getString('$key:kind');
  }

  void _saveLimitKind(String? kind) {
    final key = _resetKey;
    if (key == null) return;
    final prefs = ref.read(sharedPreferencesProvider);
    if (kind == null) {
      prefs.remove('$key:kind').ignore();
    } else {
      prefs.setString('$key:kind', kind).ignore();
    }
  }

  void _saveReset(bool contextual, DateTime? resetAt) {
    final key = _resetKey;
    if (key == null) return;
    final prefs = ref.read(sharedPreferencesProvider);
    final storageKey = '$key:${contextual ? 'topic' : 'main'}';
    unawaited(
      resetAt == null
          ? prefs.remove(storageKey)
          : prefs.setInt(storageKey, resetAt.millisecondsSinceEpoch),
    );
  }

  void _setReplyReset(bool contextual, int? retryAfterSeconds) {
    final resetAt = retryAfterSeconds == null || retryAfterSeconds <= 0
        ? null
        : ref
              .read(askClockProvider)()
              .add(Duration(seconds: retryAfterSeconds));
    final before = state.resetTimes;
    if ((contextual ? before.topic : before.main) == resetAt) return;
    state = state.copyWith(
      resetTimes: contextual
          ? (main: before.main, topic: resetAt)
          : (main: resetAt, topic: before.topic),
    );
    _saveReset(contextual, resetAt);
    expireReplyLimits();
  }

  /// Recheck on wake as well as at the nearest known deadline.
  void expireReplyLimits() {
    _resetTimer?.cancel();
    final now = ref.read(askClockProvider)();
    final before = state.resetTimes;
    final mainExpired = before.main != null && !before.main!.isAfter(now);
    final topicExpired = before.topic != null && !before.topic!.isAfter(now);
    final main = mainExpired ? null : before.main;
    final topic = topicExpired ? null : before.topic;
    if (mainExpired || topicExpired) {
      state = state.copyWith(
        resetTimes: (main: main, topic: topic),
        clearRemaining: mainExpired,
        clearLimitKind: main == null && topic == null,
        clearProblem: mainExpired && state.problem == AskProblem.limit,
        clearTopicRemaining: topicExpired,
        clearTopicProblem:
            topicExpired && state.topicProblem == AskProblem.limit,
      );
      if (mainExpired) _saveReset(false, null);
      if (topicExpired) _saveReset(true, null);
      if (main == null && topic == null) _saveLimitKind(null);
    }
    final next = main == null
        ? topic
        : (topic == null || main.isBefore(topic) ? main : topic);
    if (next != null) {
      _resetTimer = Timer(next.difference(now), expireReplyLimits);
    }
  }

  void activate() {
    _active = true;
    if (_legacy && _id == null && !state.loading && !state.loadFailed) {
      unawaited(load());
    }
  }

  /// Fetch directly by the ID in the notification. The server checks account ownership.
  Future<void> reload({String? conversationId}) async {
    if (conversationId != null) _reloadTarget = conversationId;
    if (_mutating || state.loading || _id == null) return;
    final generation = _generation;
    final refresh = ++_refresh;
    final messages = state.messages;
    final currentId = _id;
    final requestedId = _reloadTarget;
    _reloadTarget = null;
    try {
      final target = requestedId ?? currentId;
      if (target == null) return;
      final history = _legacy && requestedId == null
          ? await _api.chatHistory()
          : await _api.chatConversation(target);
      if (!_current(generation) || _refresh != refresh) return;
      if (_mutating || !identical(state.messages, messages)) {
        if (requestedId != null) {
          if (_mutating) {
            _reloadTarget ??= requestedId;
          } else {
            unawaited(reload(conversationId: requestedId));
          }
        }
        return;
      }
      // An old notification can point to a deleted thread or another account.
      if (requestedId != null && history.kind != 'dhruv') return;
      final changed = _id != history.id;
      final transcript = _transcript(history);
      final newQuestion =
          transcript.where((message) => message.mine).length !=
          messages.where((message) => message.mine).length;
      _id = history.id;
      state = state.copyWith(
        messages: transcript,
        earlierMessageCount: transcript.length - history.messages.length,
        conversationId: history.id,
        loadFailed: false,
        clearRemaining: changed || newQuestion,
        clearTopicRemaining: changed,
        clearTopicProblem: changed,
        clearProblem:
            changed || (newQuestion && state.problem == AskProblem.limit),
        clearWelcome: changed,
        welcomePending: !changed && state.welcomePending,
      );
    } catch (_) {
      // Keep the current chat when the background refresh fails.
    }
  }

  List<ChatMessage> _transcript(ChatHistory history) => [
    if (_previous case final previous? when previous.id != history.id)
      ...previous.messages,
    ...history.messages,
  ];

  Future<ChatHistory?> _readPrevious() async {
    try {
      return await _api.previousChatHistory();
    } catch (_) {
      // The active chat is usable even when the previous thread could not be fetched.
      return null;
    }
  }

  Future<void> load() async {
    if (_mutating || _seenKey == null) return;
    final generation = _generation;
    _mutating = true;
    state = state.copyWith(loading: true, loadFailed: false, needsBirth: false);
    try {
      DhruvWelcome? welcome;
      if (!_legacy) {
        try {
          welcome = await _api.dhruvWelcome(
            lang: ref.read(settingsProvider).lang,
          );
        } on ApiException catch (e) {
          if (e.status != 404 && e.status != 405) rethrow;
          if (!_current(generation)) return;
          _legacy = true;
        }
        if (!_current(generation)) return;
      }
      if (_legacy && !_active) {
        state = state.copyWith(loading: false);
        return;
      }
      final previous = welcome == null
          ? Future<ChatHistory?>.value()
          : _readPrevious();
      final h = welcome == null
          ? await _api.chatHistory()
          : await _api.chatConversation(welcome.conversationId);
      final previousHistory = await previous;
      if (!_current(generation)) return;
      _previous = previousHistory;
      _id = h.id;
      final seenKey = _seenKey;
      final unread =
          welcome != null &&
          seenKey != null &&
          ref.read(sharedPreferencesProvider).getBool(seenKey) != true;
      final transcript = _transcript(h);
      final earlierMessageCount = transcript.length - h.messages.length;
      final welcomeMessage = welcome?.message;
      if (unread &&
          welcomeMessage != null &&
          !h.messages.any((m) => !m.mine && m.text == welcomeMessage)) {
        transcript.add(ChatMessage(role: 'assistant', text: welcomeMessage));
      }
      state = state.copyWith(
        loading: false,
        messages: transcript,
        earlierMessageCount: earlierMessageCount,
        conversationId: h.id,
        welcome: unread ? welcome : null,
        welcomePending: unread,
      );
    } on ApiException catch (e) {
      if (!_current(generation)) return;
      final needsBirth = e.status == 409;
      state = state.copyWith(
        loading: false,
        needsBirth: needsBirth,
        loadFailed: !needsBirth,
      );
    } catch (_) {
      if (_current(generation)) {
        state = state.copyWith(loading: false, loadFailed: true);
      }
    } finally {
      if (_current(generation)) {
        _mutating = false;
        if (_reloadTarget != null && _id != null) unawaited(reload());
      }
    }
  }

  Future<void> revealWelcome() async {
    final key = _seenKey;
    if (!state.welcomePending || key == null) return;
    state = state.copyWith(welcomePending: false);
    ref.read(analyticsProvider).event(AnalyticsEvent.dhruvWelcomeSeen);
    await ref.read(sharedPreferencesProvider).setBool(key, true);
  }

  void _reportLimit(String? kind) {
    if (state.remaining == 0 || state.topicRemaining == 0 || state.problem == AskProblem.limit ||
        state.topicProblem == AskProblem.limit) {
      return;
    }
    ref.read(analyticsProvider).event(AnalyticsEvent.limitReached, {
      'source': 'app',
      'kind': ?kind,
    });
  }

  Future<bool> send(String text, {AskTopic? topic, ChatPhoto? photo, bool useMainAllowance = false}) async {
    final id = _id;
    final t = text.trim();
    if (id == null ||
        (t.isEmpty && photo == null) ||
        _mutating ||
        state.sending ||
        state.welcomePending) {
      return false;
    }
    final generation = _generation;
    _mutating = true;
    final before = state.messages;
    final contextual = topic != null && !useMainAllowance;
    final userText = photo == null ? t : (t.isEmpty ? '[photo]' : '[photo] $t');
    final user = ChatMessage(role: 'user', text: userText);
    state = state.copyWith(
      messages: [...before, user],
      sending: true,
      clearProblem: !contextual,
      clearTopicProblem: contextual,
      clearAction: true,
    );
    var answer = '';
    void show() => state = state.copyWith(
      messages: [
        ...before,
        user,
        ChatMessage(role: 'assistant', text: answer),
      ],
    );
    try {
      await for (final e in _api.sendChat(
        id,
        t,
        lang: ref.read(settingsProvider).lang,
        topic: topic,
        photo: photo,
      )) {
        if (!_current(generation)) return false;
        switch (e) {
          case ChatDelta():
            answer += e.text;
            show();
          case ChatReplace():
            answer = e.text;
            show();
          case ChatDone():
            _setReplyReset(
              contextual,
              e.remaining == 0 ? e.retryAfterSeconds : null,
            );
            if (e.remaining == 0) _reportLimit(e.limitKind);
            if (e.limitKind != null || e.remaining > 0) _saveLimitKind(e.limitKind);
            if (e.limitKind != null) _setReplyReset(!contextual, e.remaining == 0 ? e.retryAfterSeconds : null);
            state = state.copyWith(
              sending: false,
              messages: e.replySource == null || answer.isEmpty ? null : [
                ...before, user, ChatMessage(role: 'assistant', text: answer, source: e.replySource),
              ],
              remaining: !contextual || e.limitKind != null ? e.remaining : null,
              topicRemaining: contextual || e.limitKind != null ? e.remaining : null,
              limitKind: e.limitKind,
              clearLimitKind: e.remaining > 0,
              clearWelcome: true,
              action: e.action,
            );
            if (e.followup case final offer?) ref.read(followupsProvider.notifier).offered(offer);
        }
      }
      if (!_current(generation)) return false;
      ref.read(analyticsProvider).event(AnalyticsEvent.askMessage, {
        'source': 'app',
      });
      return true;
    } on ApiException catch (e) {
      if (!_current(generation)) return false;
      final problem = switch (e.status) {
        429 when e.reason == 'daily_limit' || e.limitKind != null => AskProblem.limit,
        429 => AskProblem.rate,
        503 => AskProblem.down,
        _ => AskProblem.other,
      };
      if (problem == AskProblem.limit) {
        _reportLimit(e.limitKind);
        _setReplyReset(contextual, e.retryAfterSeconds);
        if (e.limitKind != null) {
          _saveLimitKind(e.limitKind);
          _setReplyReset(!contextual, e.retryAfterSeconds);
        }
      }
      if (e.status == 429) {
        ref.read(analyticsProvider).event(AnalyticsEvent.askLimit, {
          'source': 'app',
        });
      }
      state = state.copyWith(
        messages: before,
        sending: false,
        limitKind: e.limitKind,
        remaining: e.limitKind != null ? 0 : null,
        topicRemaining: e.limitKind != null ? 0 : null,
        problem: contextual ? null : problem,
        topicProblem: contextual ? problem : null,
        refusedReminder: problem == AskProblem.limit && !contextual ? before.lastOrNull?.createdAt : null,
      );
      return false;
    } catch (_) {
      if (_current(generation)) {
        state = state.copyWith(
          messages: before,
          sending: false,
          problem: contextual ? null : AskProblem.other,
          topicProblem: contextual ? AskProblem.other : null,
        );
      }
      return false;
    } finally {
      if (_current(generation)) {
        _mutating = false;
        if (_reloadTarget != null) unawaited(reload());
      }
    }
  }

  Future<void> clear() async {
    final id = _id;
    if (id == null || _mutating || state.sending) return;
    final generation = _generation;
    _mutating = true;
    try {
      final previous = _previous;
      if (previous != null && previous.id != id) {
        await _api.deleteChat(previous.id);
        if (!_current(generation)) return;
        _previous = null;
        state = state.copyWith(
          messages: state.messages.skip(previous.messages.length).toList(),
          earlierMessageCount: 0,
        );
      }
      await _api.deleteChat(id);
    } catch (_) {
      if (_current(generation)) {
        state = state.copyWith(problem: AskProblem.other);
      }
      return;
    } finally {
      if (_current(generation)) _mutating = false;
    }
    if (!_current(generation)) return;
    _id = null;
    state = AskState(resetTimes: state.resetTimes);
    unawaited(ref.read(followupsProvider.notifier).refresh()); // the server forgets this chat's events with it
    await load();
  }
}

final askProvider = NotifierProvider.autoDispose<AskController, AskState>(
  AskController.new,
);
