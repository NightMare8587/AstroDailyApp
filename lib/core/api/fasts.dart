import 'models.dart';
import 'muhurta.dart' show clockOf;

DateTime _dateOf(String iso) {
  final d = DateTime.parse(iso.substring(0, 10));
  return DateTime(d.year, d.month, d.day);
}

class FastWindow {
  const FastWindow({required this.date, required this.start, this.end, this.endAt});
  final DateTime date; // home-city calendar date of the window start
  final String start; // "HH:MM" at the home city
  final DateTime? endAt;
  final String? end; // "HH:MM" at the home city, null if Dwadashi ends before sunrise

  factory FastWindow.fromJson(Map<String, dynamic> j) {
    final startIso = j['start'] as String;
    final endIso = j['end'] as String?;
    return FastWindow(
      date: _dateOf(startIso),
      start: clockOf(startIso),
      endAt: endIso == null ? null : DateTime.parse(endIso),
      end: endIso == null ? null : clockOf(endIso),
    );
  }
}

class FastDay {
  const FastDay({
    required this.kind,
    required this.date,
    required this.name,
    required this.paksha,
    this.parana,
    this.moonrise,
    this.pradoshKaal,
  });

  final String kind; // ekadashi | pradosh | sankashti | purnima
  final DateTime date;
  final Named name;
  final String paksha; // shukla | krishna
  final FastWindow? parana;
  final String? moonrise; // "HH:MM" at the home city
  final FastWindow? pradoshKaal;

  factory FastDay.fromJson(Map<String, dynamic> j) => FastDay(
        kind: j['kind'] as String,
        date: _dateOf(j['date'] as String),
        name: Named.fromJson(j['name'] as Map<String, dynamic>),
        paksha: j['paksha'] as String,
        parana: j['parana'] == null ? null : FastWindow.fromJson(j['parana'] as Map<String, dynamic>),
        moonrise: j['moonrise'] == null ? null : clockOf(j['moonrise'] as String),
        pradoshKaal: j['pradosh_kaal'] == null ? null : FastWindow.fromJson(j['pradosh_kaal'] as Map<String, dynamic>),
      );
}

class FastsSchedule {
  const FastsSchedule({
    required this.kept,
    required this.timezone,
    this.place,
    required this.fasts,
    this.ongoing,
  });

  final List<String> kept;
  final String timezone;
  final Place? place;
  final List<FastDay> fasts;
  final FastDay? ongoing;

  factory FastsSchedule.fromJson(Map<String, dynamic> j) => FastsSchedule(
        kept: List<String>.from(j['kept'] as List),
        timezone: j['timezone'] as String,
        place: j['place'] == null ? null : Place.fromJson(j['place'] as Map<String, dynamic>),
        ongoing: j['ongoing'] == null ? null : FastDay.fromJson(j['ongoing'] as Map<String, dynamic>),
        fasts: [for (final f in j['fasts'] as List) FastDay.fromJson(f as Map<String, dynamic>)],
      );
}
