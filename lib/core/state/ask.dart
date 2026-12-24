import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../api/chat.dart';
import '../analytics/analytics.dart';
import 'providers.dart';

/// Why the last send failed, so the screen can say it in words.
enum AskProblem { limit, down, other }

class AskState {
  const AskState({this.loading = true, this.loadFailed = false, this.messages = const [], this.sending = false, this.problem, this.remaining});
  final bool loading;
  final bool loadFailed;
  final List<ChatMessage> messages;
  final bool sending;
  final AskProblem? problem;
  final int? remaining; // messages left today, known after the first reply

  AskState copyWith({bool? loading, bool? loadFailed, List<ChatMessage>? messages, bool? sending, AskProblem? problem, bool clearProblem = false, int? remaining, bool clearRemaining = false}) => AskState(
        loading: loading ?? this.loading,
        loadFailed: loadFailed ?? this.loadFailed,
        messages: messages ?? this.messages,
        sending: sending ?? this.sending,
        problem: clearProblem ? null : (problem ?? this.problem),
        remaining: clearRemaining ? null : (remaining ?? this.remaining),
      );
}

/// The ongoing chat with the guide. Loads the latest conversation (or starts one) the first time it is read.
class AskController extends Notifier<AskState> {
  AskController([this.topic]);

  /// Set for a chat opened from a screen: a new chat about that, with its own allowance, closed with the screen.
  final AskTopic? topic;
  String? _id;

  @override
  AskState build() {
    if (topic == null) ref.keepAlive();
    Future.microtask(load);
    return const AskState();
  }

  ApiClient get _api => ref.read(apiClientProvider);

  Future<void> reload() async {
    if (topic != null || state.loading || state.sending) return;
    final before = state;
    try {
      final history = await _api.chatHistory();
      // A send or another history update may have changed the chat while we waited.
      if (!ref.mounted || !identical(state, before)) return;
      final changed = _id != history.id || before.messages.length != history.messages.length;
      _id = history.id;
      state = before.copyWith(
        messages: history.messages,
        loadFailed: false,
        clearRemaining: changed,
      );
    } catch (_) {
      // Keep the current chat when the background refresh fails.
    }
  }

  Future<void> load() async {
    state = state.copyWith(loading: true, loadFailed: false);
    try {
      final t = topic;
      if (t != null) {
        _id = await _api.openTopicChat(t);
        state = state.copyWith(loading: false);
        return;
      }
      final h = await _api.chatHistory();
      _id = h.id;
      state = state.copyWith(loading: false, messages: h.messages);
    } catch (_) {
      state = state.copyWith(loading: false, loadFailed: true);
    }
  }

  /// Sends [text] and shows the answer as it is written. Returns false when it failed, so the screen can put the text
  /// back in the box.
  Future<bool> send(String text) async {
    final id = _id;
    final t = text.trim();
    if (id == null || t.isEmpty || state.sending) return false;
    final before = state.messages;
    state = state.copyWith(messages: [...before, ChatMessage(role: 'user', text: t)], sending: true, clearProblem: true);
    var answer = '';
    void show() => state = state.copyWith(messages: [...before, ChatMessage(role: 'user', text: t), ChatMessage(role: 'assistant', text: answer)]);
    try {
      await for (final e in _api.sendChat(id, t, lang: ref.read(settingsProvider).lang)) {
        switch (e) {
          case ChatDelta():
            answer += e.text;
            show();
          case ChatReplace():
            answer = e.text;
            show();
          case ChatDone():
            state = state.copyWith(sending: false, remaining: e.remaining);
        }
      }
      ref.read(analyticsProvider).event(AnalyticsEvent.askMessage, {'source': 'app'});
      return true;
    } on ApiException catch (e) {
      if (e.status == 429) ref.read(analyticsProvider).event(AnalyticsEvent.askLimit, {'source': 'app'});
      // Nothing is saved on a failure, so the message leaves the list and the person can send it again.
      state = state.copyWith(messages: before, sending: false, problem: e.status == 429 ? AskProblem.limit : (e.status == 503 ? AskProblem.down : AskProblem.other));
      return false;
    } catch (_) {
      state = state.copyWith(messages: before, sending: false, problem: AskProblem.other);
      return false;
    }
  }

  /// Deletes this chat and starts an empty one.
  Future<void> clear() async {
    final id = _id;
    if (id == null || state.sending) return;
    try {
      await _api.deleteChat(id);
    } catch (_) {
      state = state.copyWith(problem: AskProblem.other);
      return;
    }
    state = const AskState(remaining: null);
    await load();
  }
}

/// The chat for [AskTopic] (a fresh one each time its screen opens), or the ongoing chat for null.
final askFor = NotifierProvider.autoDispose.family<AskController, AskState, AskTopic?>(AskController.new);

/// The ongoing chat on the Ask tab.
final askProvider = askFor(null);
