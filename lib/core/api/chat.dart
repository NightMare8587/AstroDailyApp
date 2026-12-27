import 'dart:typed_data';

/// One photo chosen in the Dhruv chat: already downscaled to a JPEG (max 1280 px) with EXIF/location metadata removed.
class ChatPhoto {
  const ChatPhoto({required this.bytes, this.mimeType = 'image/jpeg'});
  final Uint8List bytes;
  final String mimeType;
}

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

/// The answer is complete and saved; [remaining] messages are left today. [action] is an optional app action
/// (for example "open_match") that older app versions safely ignore.
class ChatDone extends ChatEvent {
  const ChatDone(this.remaining, {this.retryAfterSeconds, this.action});
  final int remaining;
  final int? retryAfterSeconds;
  final String? action;
}

/// Screen context attached to a message in Dhruv ("Ask about this"). [source] is one of the server's topics (planet, today,
/// week, worship, chart, period, calendar, moon, datecheck, match); [label] and [note] are plain display text the guide is told about;
/// [starters] are the tappable first questions, in the app's language.
class AskTopic {
  const AskTopic({required this.source, required this.label, this.note = '', this.starters = const []});
  final String source;
  final String label;
  final String note;
  final List<String> starters;
}
