/// One message in the chat with the guide. [role] is `user` or `assistant`.
class ChatMessage {
  const ChatMessage({required this.role, required this.text});
  final String role;
  final String text;

  bool get mine => role == 'user';

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(role: j['role'] as String, text: j['text'] as String);
}

/// The ongoing chat: its id on the server and what has been said so far.
class ChatHistory {
  const ChatHistory({required this.id, required this.messages});
  final String id;
  final List<ChatMessage> messages;
}

/// One step of the guide's answer as it arrives.
sealed class ChatEvent {
  const ChatEvent();
}

/// More text to add to the answer.
class ChatDelta extends ChatEvent {
  const ChatDelta(this.text);
  final String text;
}

/// The finished answer is this text instead (the tone check swapped it, or it is a fixed safety answer).
class ChatReplace extends ChatEvent {
  const ChatReplace(this.text);
  final String text;
}

/// The answer is complete and saved; [remaining] messages are left today.
class ChatDone extends ChatEvent {
  const ChatDone(this.remaining);
  final int remaining;
}
