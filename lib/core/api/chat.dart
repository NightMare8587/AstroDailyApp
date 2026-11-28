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

/// The guide's answer, and how many messages are left today.
class ChatReply {
  const ChatReply({required this.message, required this.remaining});
  final ChatMessage message;
  final int remaining;
}
