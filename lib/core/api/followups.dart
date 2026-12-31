/// An event the person told Dhruv about, such as a job interview. While it is not [accepted] it is an offer: Dhruv
/// only asks how it went after a yes. Personal: it never goes into analytics, logs or notifications.
class DhruvFollowup {
  const DhruvFollowup({required this.id, required this.label, required this.date, this.accepted = false});

  final String id, label;
  final String date; // YYYY-MM-DD, the person's own day
  final bool accepted;

  DhruvFollowup accept() => DhruvFollowup(id: id, label: label, date: date, accepted: true);

  /// Null when something needed is missing, so that one odd entry never costs the reply or the list it came with.
  static DhruvFollowup? tryParse(Object? json) {
    if (json is! Map) return null;
    final id = json['id'], label = json['label'], date = json['date'];
    if (id is! String || id.isEmpty || label is! String || label.trim().isEmpty) return null;
    if (date is! String || DateTime.tryParse(date) == null) return null;
    return DhruvFollowup(id: id, label: label.trim(), date: date, accepted: json['status'] == 'accepted');
  }
}

/// How often Dhruv may start a chat. The names are the server's.
enum DhruvFrequency { daily, important, off }
