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
  const DecisionAnswer({required this.choice, this.task, required this.question, required this.messages, required this.whenLine, this.when});
  final String choice; // marriage | job | money | date
  final String? task; // choice "date": what it is for
  final Named question;
  final List<Named> messages;
  final Named whenLine;
  final DecisionWhen? when; // null while locked

  factory DecisionAnswer.fromJson(Map<String, dynamic> j) => DecisionAnswer(
        choice: j['choice'] as String,
        task: j['task'] as String?,
        question: Named.fromJson(j['question'] as Map<String, dynamic>),
        messages: [for (final m in j['messages'] as List) Named.fromJson(m as Map<String, dynamic>)],
        whenLine: Named.fromJson(j['when_line'] as Map<String, dynamic>),
        when: j['when'] == null ? null : DecisionWhen.fromJson(j['when'] as Map<String, dynamic>),
      );
}

class Decision {
  const Decision({required this.locked, this.answer});
  final bool locked;
  final DecisionAnswer? answer; // null until the person has asked

  factory Decision.fromJson(Map<String, dynamic> j) => Decision(
        locked: j['locked'] as bool,
        answer: j['answer'] == null ? null : DecisionAnswer.fromJson(j['answer'] as Map<String, dynamic>),
      );
}
