import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics.dart';
import '../api/api_client.dart';
import '../api/chat.dart';
import 'auth.dart';
import 'providers.dart';

enum AskProblem { limit, down, other }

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
    this.welcome,
    this.conversationId,
    this.welcomePending = false,
  });

  final bool loading, loadFailed, needsBirth, sending, welcomePending;
  final List<ChatMessage> messages;
  final int earlierMessageCount;
  final AskProblem? problem;
  final int? remaining;
  final DhruvWelcome? welcome;
  final String? conversationId;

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
    DhruvWelcome? welcome,
    bool? welcomePending,
    bool clearWelcome = false,
    String? conversationId,
  }) => AskState(
    loading: loading ?? this.loading,
    loadFailed: loadFailed ?? this.loadFailed,
    needsBirth: needsBirth ?? this.needsBirth,
    messages: messages ?? this.messages,
    earlierMessageCount: earlierMessageCount ?? this.earlierMessageCount,
    sending: sending ?? this.sending,
    problem: clearProblem ? null : (problem ?? this.problem),
    remaining: clearRemaining ? null : (remaining ?? this.remaining),
    welcome: clearWelcome ? null : (welcome ?? this.welcome),
    welcomePending: welcomePending ?? this.welcomePending,
    conversationId: conversationId ?? this.conversationId,
  );
}

/// Topic chats keep their own conversation and limits. The main tab warms up after consent.
class AskController extends Notifier<AskState> {
  AskController([this.topic]);

  final AskTopic? topic;
  String? _id;
  ChatHistory? _previous;
  int _refresh = 0;
  String? _seenKey;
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
    _reloadTarget = null;
    _active = false;
    _legacy = false;
    _mutating = false;
    final user = ref.watch(
      authProvider.select((a) => a.user?.consented == true ? a.user?.id : null),
    );
    if (user != null) {
      _seenKey = 'dhruv_welcome_seen:$user';
      Future.microtask(() {
        if (_current(generation)) unawaited(load());
      });
    }
    return AskState(loading: user != null);
  }

  ApiClient get _api => ref.read(apiClientProvider);
  bool _current(int generation) => ref.mounted && _generation == generation;

  void activate() {
    _active = true;
    if (_legacy && _id == null && !state.loading && !state.loadFailed) {
      unawaited(load());
    }
  }

  /// Fetch directly by the ID in the notification. The server checks account ownership.
  Future<void> reload({String? conversationId}) async {
    if (topic != null) return;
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
      final t = topic;
      if (t != null) {
        final id = await _api.openTopicChat(t);
        if (!_current(generation)) return;
        _id = id;
        state = state.copyWith(loading: false);
        return;
      }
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
      final needsBirth = topic == null && e.status == 409;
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

  Future<bool> send(String text) async {
    final id = _id;
    final t = text.trim();
    if (id == null ||
        t.isEmpty ||
        _mutating ||
        state.sending ||
        state.welcomePending) {
      return false;
    }
    final generation = _generation;
    _mutating = true;
    final before = state.messages;
    final user = ChatMessage(role: 'user', text: t);
    state = state.copyWith(
      messages: [...before, user],
      sending: true,
      clearProblem: true,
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
            state = state.copyWith(
              sending: false,
              remaining: e.remaining,
              clearWelcome: true,
            );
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
        429 => AskProblem.limit,
        503 => AskProblem.down,
        _ => AskProblem.other,
      };
      if (problem == AskProblem.limit) {
        ref.read(analyticsProvider).event(AnalyticsEvent.askLimit, {
          'source': 'app',
        });
      }
      state = state.copyWith(
        messages: before,
        sending: false,
        problem: problem,
      );
      return false;
    } catch (_) {
      if (_current(generation)) {
        state = state.copyWith(
          messages: before,
          sending: false,
          problem: AskProblem.other,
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
    state = const AskState();
    await load();
  }
}

final askFor = NotifierProvider.autoDispose
    .family<AskController, AskState, AskTopic?>(AskController.new);
final askProvider = askFor(null);
