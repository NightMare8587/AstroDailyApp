import 'models.dart';
import 'muhurta.dart';

/// Good days for one activity.
class DecisionDates {
  const DecisionDates({required this.task, required this.days});
  final String task;
  final List<MuhurtaDay> days;

  factory DecisionDates.fromJson(Map<String, dynamic> j) => DecisionDates(
        task: j['task'] as String,
        days: [for (final d in j['days'] as List) MuhurtaDay.fromJson(d as Map<String, dynamic>)],
      );
}

/// The dates behind the lock. The server leaves them out while the account is locked.
class DecisionWhen {
  const DecisionWhen({this.day, required this.groups});
  final MuhurtaDay? day; // the date asked about
  final List<DecisionDates> groups;

  factory DecisionWhen.fromJson(Map<String, dynamic> j) => DecisionWhen(
        day: j['day'] == null ? null : MuhurtaDay.fromJson(j['day'] as Map<String, dynamic>),
        groups: [for (final g in j['groups'] as List) DecisionDates.fromJson(g as Map<String, dynamic>)],
      );
}

/// Dhruv's one free answer, written by the server from the person's chart.
class DecisionAnswer {
  const DecisionAnswer({required this.choice, this.task, required this.question, required this.messages, required this.whenLine, this.when, this.moreDates = 0});
  final String choice; // marriage | single | trouble | job | money | family | studies | other | date
  final String? task; // choice "date": what it is for
  final Named question;
  final List<Named> messages;
  final Named whenLine;
  final int moreDates;
  final DecisionWhen? when; // null while locked

  factory DecisionAnswer.fromJson(Map<String, dynamic> j) => DecisionAnswer(
        choice: j['choice'] as String,
        task: j['task'] as String?,
        question: Named.fromJson(j['question'] as Map<String, dynamic>),
        messages: [for (final m in j['messages'] as List) Named.fromJson(m as Map<String, dynamic>)],
        whenLine: Named.fromJson(j['when_line'] as Map<String, dynamic>),
        moreDates: j['more_dates'] as int? ?? 0,
        when: j['when'] == null ? null : DecisionWhen.fromJson(j['when'] as Map<String, dynamic>),
      );
}

/// What the server understood of a question typed under "Something else".
class TopicGuess {
  const TopicGuess({required this.kind, this.topic, required this.line});
  final String kind; // topic | general | crisis
  final String? topic; // sent back with choice "other"; null for a crisis message
  final String line; // what Dhruv says back, in the language asked for

  /// Throws on anything that is not a whole answer: a typed question is never answered on a guess of our own.
  factory TopicGuess.fromJson(Map<String, dynamic> j) {
    final kind = j['kind'] as String, topic = j['topic'] as String?;
    if (!const {'topic', 'general', 'crisis'}.contains(kind) || (kind != 'crisis' && topic == null)) {
      throw const FormatException('topic guess');
    }
    return TopicGuess(kind: kind, topic: topic, line: j['line'] as String);
  }
}

class Decision {
  const Decision({required this.locked, this.answer, this.available = true});
  final bool available;
  final bool locked;
  final DecisionAnswer? answer; // null until the person has asked

  factory Decision.fromJson(Map<String, dynamic> j) => Decision(
        locked: j['locked'] as bool,
        answer: j['answer'] == null ? null : DecisionAnswer.fromJson(j['answer'] as Map<String, dynamic>),
      );
}
