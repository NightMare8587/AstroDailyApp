import 'models.dart';

/// "HH:MM" read straight from an ISO time with the place's offset: the digits are already that place's clock.
String clockOf(String iso) => RegExp(r'T(\d{2}:\d{2})').firstMatch(iso)?.group(1) ?? iso;

/// A stretch of one day that suits the task, with what makes it good.
class MuhurtaWindow {
  const MuhurtaWindow({required this.start, required this.end, required this.startAt, required this.endAt, required this.reasons});
  final String start; // "HH:MM" at the person's place
  final String end;
  final DateTime startAt; // the same moments as instants, to compare with now
  final DateTime endAt;
  final List<Named> reasons;

  factory MuhurtaWindow.fromJson(Map<String, dynamic> j) => MuhurtaWindow(
        start: clockOf(j['start'] as String),
        end: clockOf(j['end'] as String),
        startAt: DateTime.parse(j['start'] as String),
        endAt: DateTime.parse(j['end'] as String),
        reasons: [for (final r in j['reasons'] as List) Named.fromJson(r as Map<String, dynamic>)],
      );

  String get range => '$start–$end';
}

class MuhurtaDay {
  const MuhurtaDay({required this.date, required this.rating, required this.windows, required this.avoid});
  final DateTime date;
  final String rating; // best | good | okay | avoid
  final List<MuhurtaWindow> windows;
  final List<Named> avoid; // why the day is avoided

  bool get isAvoid => rating == 'avoid';

  factory MuhurtaDay.fromJson(Map<String, dynamic> j) {
    final d = DateTime.parse(j['date'] as String);
    return MuhurtaDay(
      date: DateTime(d.year, d.month, d.day),
      rating: j['rating'] as String,
      windows: [for (final w in j['windows'] as List) MuhurtaWindow.fromJson(w as Map<String, dynamic>)],
      avoid: [for (final r in j['avoid'] as List) Named.fromJson(r as Map<String, dynamic>)],
    );
  }
}

/// A fixed 30-day preview. Only the first day includes its windows and reasons.
class MuhurtaPreview {
  const MuhurtaPreview({
    required this.first,
    required this.second,
    required this.bestAhead,
    required this.moreCount,
    required this.timezone,
    required this.taraApplied,
  });

  final MuhurtaDay? first;
  final ({DateTime date, String rating})? second;
  final bool bestAhead;
  final int moreCount;
  final String timezone;
  final bool taraApplied;

  factory MuhurtaPreview.fromJson(Map<String, dynamic> j) {
    final first = j['first'] as Map<String, dynamic>?;
    final second = j['second'] as Map<String, dynamic>?;
    return MuhurtaPreview(
      first: first == null ? null : MuhurtaDay.fromJson(first),
      second: second == null
          ? null
          : (date: DateTime.parse(second['date'] as String), rating: second['rating'] as String),
      bestAhead: j['best_ahead'] as bool,
      moreCount: j['more_count'] as int,
      timezone: j['timezone'] as String,
      taraApplied: j['tara_applied'] as bool,
    );
  }
}

/// One choghadiya slot of the day or night.
class ChoghadiyaSlot {
  const ChoghadiyaSlot({required this.name, required this.start, required this.end, required this.startAt, required this.endAt, required this.nature, required this.meaning, required this.night});
  final Named name;
  final String start;
  final String end;
  final DateTime startAt;
  final DateTime endAt;
  final String nature; // good | neutral | bad
  final Named meaning;
  final bool night;

  factory ChoghadiyaSlot.fromJson(Map<String, dynamic> j) => ChoghadiyaSlot(
        name: Named.fromJson(j['name'] as Map<String, dynamic>),
        start: clockOf(j['start'] as String),
        end: clockOf(j['end'] as String),
        startAt: DateTime.parse(j['start'] as String),
        endAt: DateTime.parse(j['end'] as String),
        nature: j['nature'] as String,
        meaning: Named.fromJson(j['meaning'] as Map<String, dynamic>),
        night: j['night'] as bool,
      );

  String get range => '$start–$end';
  bool covers(DateTime now) => !now.isBefore(startAt) && now.isBefore(endAt);
}

/// Rahu Kaal, Yamaganda, Gulika Kaal or Abhijit Muhurat.
class DaySpan {
  const DaySpan({required this.key, required this.name, required this.start, required this.end});
  final String key;
  final Named name;
  final String start;
  final String end;

  factory DaySpan.fromJson(Map<String, dynamic> j) => DaySpan(
        key: j['key'] as String,
        name: Named.fromJson(j['name'] as Map<String, dynamic>),
        start: clockOf(j['start'] as String),
        end: clockOf(j['end'] as String),
      );

  String get range => '$start–$end';
}

/// One of the 15 muhurtas of the daytime.
class DayMuhurta {
  const DayMuhurta({required this.number, required this.name, required this.start, required this.end, required this.startAt, required this.endAt, required this.good});
  final int number; // 1..15
  final Named name;
  final String start;
  final String end;
  final DateTime startAt;
  final DateTime endAt;
  final bool good;

  factory DayMuhurta.fromJson(Map<String, dynamic> j) => DayMuhurta(
        number: j['number'] as int,
        name: Named.fromJson(j['name'] as Map<String, dynamic>),
        start: clockOf(j['start'] as String),
        end: clockOf(j['end'] as String),
        startAt: DateTime.parse(j['start'] as String),
        endAt: DateTime.parse(j['end'] as String),
        good: j['nature'] == 'good',
      );

  String get range => '$start–$end';
  bool covers(DateTime now) => !now.isBefore(startAt) && now.isBefore(endAt);
}

/// One day in full for a task.
class MuhurtaDetail {
  const MuhurtaDetail({required this.date, required this.sunrise, required this.sunset, required this.tithi, required this.paksha, required this.nakshatra, required this.choghadiya, required this.spans, required this.muhurtas, required this.task});
  final DateTime date;
  final String? sunrise; // both null on a day without a sunrise (far north); then the lists below are empty
  final String? sunset;
  final Named tithi;
  final String paksha; // shukla | krishna
  final Named nakshatra;
  final List<ChoghadiyaSlot> choghadiya; // the eight day slots, then the eight night slots
  final List<DaySpan> spans;
  final List<DayMuhurta> muhurtas; // the 15 muhurtas of the daytime
  final MuhurtaDay task;

  factory MuhurtaDetail.fromJson(Map<String, dynamic> j) {
    final d = DateTime.parse(j['date'] as String);
    return MuhurtaDetail(
      date: DateTime(d.year, d.month, d.day),
      sunrise: j['sunrise'] == null ? null : clockOf(j['sunrise'] as String),
      sunset: j['sunset'] == null ? null : clockOf(j['sunset'] as String),
      tithi: Named.fromJson(j['tithi'] as Map<String, dynamic>),
      paksha: j['paksha'] as String,
      nakshatra: Named.fromJson(j['nakshatra'] as Map<String, dynamic>),
      choghadiya: [for (final s in j['choghadiya'] as List) ChoghadiyaSlot.fromJson(s as Map<String, dynamic>)],
      spans: [for (final s in j['spans'] as List) DaySpan.fromJson(s as Map<String, dynamic>)],
      muhurtas: [for (final m in j['muhurtas'] as List) DayMuhurta.fromJson(m as Map<String, dynamic>)],
      task: MuhurtaDay.fromJson(j['task'] as Map<String, dynamic>),
    );
  }

  /// The slot running at [now], if [now] falls in this day's sunrise-to-sunrise span.
  ChoghadiyaSlot? slotAt(DateTime now) {
    for (final s in choghadiya) {
      if (s.covers(now)) return s;
    }
    return null;
  }

  ChoghadiyaSlot? slotAfter(ChoghadiyaSlot cur) {
    final i = choghadiya.indexOf(cur);
    return i >= 0 && i + 1 < choghadiya.length ? choghadiya[i + 1] : null;
  }
}

/// A nearby day that rates higher than the date that was checked.
class BetterDay {
  const BetterDay({required this.date, required this.rating});
  final DateTime date;
  final String rating;
}

/// "Is this date good for this?": the verdict and its main reason for everyone; the rest (every reason, the best times,
/// better days nearby) only when [full], which is Premium.
class DateCheck {
  const DateCheck({required this.task, required this.date, required this.rating, required this.reason, required this.full, this.reasons = const [], this.windows = const [], this.better = const [], this.taraApplied = false});
  final String task;
  final DateTime date;
  final String rating; // best | good | okay | avoid
  final Named? reason;
  final bool full;
  final List<Named> reasons;
  final List<MuhurtaWindow> windows;
  final List<BetterDay> better;
  final bool taraApplied;

  factory DateCheck.fromJson(Map<String, dynamic> j) {
    DateTime day(String s) {
      final d = DateTime.parse(s);
      return DateTime(d.year, d.month, d.day);
    }

    return DateCheck(
      task: j['task'] as String,
      date: day(j['date'] as String),
      rating: j['rating'] as String,
      reason: j['reason'] == null ? null : Named.fromJson(j['reason'] as Map<String, dynamic>),
      full: j['full'] as bool,
      reasons: [for (final r in (j['reasons'] ?? []) as List) Named.fromJson(r as Map<String, dynamic>)],
      windows: [for (final w in (j['windows'] ?? []) as List) MuhurtaWindow.fromJson(w as Map<String, dynamic>)],
      better: [for (final b in (j['better'] ?? []) as List) BetterDay(date: day((b as Map<String, dynamic>)['date'] as String), rating: b['rating'] as String)],
      taraApplied: (j['tara_applied'] ?? false) as bool,
    );
  }
}
