import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../api/chat.dart';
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

  AskState copyWith({bool? loading, bool? loadFailed, List<ChatMessage>? messages, bool? sending, AskProblem? problem, bool clearProblem = false, int? remaining}) => AskState(
        loading: loading ?? this.loading,
        loadFailed: loadFailed ?? this.loadFailed,
        messages: messages ?? this.messages,
        sending: sending ?? this.sending,
        problem: clearProblem ? null : (problem ?? this.problem),
        remaining: remaining ?? this.remaining,
      );
}

/// The ongoing chat with the guide. Loads the latest conversation (or starts one) the first time it is read.
class AskController extends Notifier<AskState> {
  String? _id;

  @override
  AskState build() {
    Future.microtask(load);
    return const AskState();
  }

  ApiClient get _api => ref.read(apiClientProvider);

  Future<void> load() async {
    state = state.copyWith(loading: true, loadFailed: false);
    try {
      final h = await _api.chatHistory();
      _id = h.id;
      state = state.copyWith(loading: false, messages: h.messages);
    } catch (_) {
      state = state.copyWith(loading: false, loadFailed: true);
    }
  }

  /// Sends [text]. Returns false when it failed, so the screen can put the text back in the box.
  Future<bool> send(String text) async {
    final id = _id;
    final t = text.trim();
    if (id == null || t.isEmpty || state.sending) return false;
    final before = state.messages;
    state = state.copyWith(messages: [...before, ChatMessage(role: 'user', text: t)], sending: true, clearProblem: true);
    try {
      final r = await _api.sendChat(id, t, lang: ref.read(settingsProvider).lang);
      state = state.copyWith(messages: [...state.messages, r.message], sending: false, remaining: r.remaining);
      return true;
    } on ApiException catch (e) {
      // Nothing is saved on a failure, so the message leaves the list and the person can send it again.
      state = state.copyWith(messages: before, sending: false, problem: e.status == 429 ? AskProblem.limit : (e.status == 503 ? AskProblem.down : AskProblem.other));
      return false;
    } catch (_) {
      state = state.copyWith(messages: before, sending: false, problem: AskProblem.other);
      return false;
    }
  }
}

final askProvider = NotifierProvider<AskController, AskState>(AskController.new);
