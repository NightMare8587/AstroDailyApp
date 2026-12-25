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
  const ChatHistory({required this.id, required this.messages, this.kind});
  final String? kind;
  final String id;
  final List<ChatMessage> messages;
}

class DhruvWelcome {
  const DhruvWelcome({required this.conversationId, required this.message, required this.chips, required this.created});

  final String conversationId;
  final String message;
  final List<String> chips;
  final bool created;

  factory DhruvWelcome.fromJson(Map<String, dynamic> json) {
    final chips = List<String>.from(json['chips'] as List);
    if (chips.length != 3) throw const FormatException('Expected three welcome chips');
    return DhruvWelcome(
      conversationId: json['conversation_id'] as String,
      message: json['message'] as String,
      chips: chips,
      created: json['created'] as bool,
    );
  }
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

/// What a chat opened from a screen is about ("Ask about this"). [source] is one of the server's topics (planet, today,
/// week, worship, chart, period, calendar, moon); [label] and [note] are plain display text the guide is told about;
/// [starters] are the tappable first questions, in the app's language.
class AskTopic {
  const AskTopic({required this.source, required this.label, this.note = '', this.starters = const []});
  final String source;
  final String label;
  final String note;
  final List<String> starters;

  // The same screen asked about the same thing is the same chat while it is open.
  @override
  bool operator ==(Object other) => other is AskTopic && other.source == source && other.label == label && other.note == note;

  @override
  int get hashCode => Object.hash(source, label, note);
}
