import 'models.dart';

/// One day of the month view: the score of that day's card, the tithi, and any full or new moon or special day.
class CalendarDay {
  const CalendarDay({required this.date, required this.score, required this.tithi, required this.tithiName, required this.paksha, this.moon, this.special, this.festivals = const [], this.locked = false});
  final DateTime date; // a calendar date (midnight, no time zone meaning)
  final int score; // 1..5
  final int tithi; // 1..30
  final Named tithiName;
  final String paksha; // shukla | krishna
  final String? moon; // full | new | null
  final String? special; // special_ekadashi | special_pradosh | special_sankashti | special_purnima | null
  final List<Named> festivals; // festivals on this day, empty on most days
  final bool locked; // after tomorrow for a free account: no personal score

  factory CalendarDay.fromJson(Map<String, dynamic> j) {
    final d = DateTime.parse(j['date'] as String);
    return CalendarDay(
      date: DateTime(d.year, d.month, d.day),
      score: j['score'] as int,
      tithi: j['tithi'] as int,
      tithiName: Named.fromJson(j['tithi_name'] as Map<String, dynamic>),
      paksha: j['paksha'] as String,
      moon: j['moon'] as String?,
      special: j['special'] as String?,
      locked: j['locked'] as bool? ?? false,
      festivals: [for (final f in (j['festivals'] as List? ?? const [])) Named.fromJson(f as Map<String, dynamic>)],
    );
  }

  bool get isGood => !locked && score >= 4;
  bool get isEasy => !locked && score <= 2;
}

class CalendarMonth {
  const CalendarMonth({required this.year, required this.month, required this.days});
  final int year, month;
  final List<CalendarDay> days;

  factory CalendarMonth.fromJson(Map<String, dynamic> j) {
    final m = j['month'] as String; // YYYY-MM
    return CalendarMonth(
      year: int.parse(m.substring(0, 4)),
      month: int.parse(m.substring(5, 7)),
      days: (j['days'] as List).map((e) => CalendarDay.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  CalendarDay? day(int n) => n >= 1 && n <= days.length ? days[n - 1] : null;
}
