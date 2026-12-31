import 'models.dart';

/// A card's good or go-easy time as real moments on [day]. The card's clock digits are the place's own; the phone is
/// assumed to be in that same place (the default for someone using the app at home).
class DayWindow {
  DayWindow(this.window, DateTime day)
    : start = _at(window.start, day),
      end = _endAt(window, day);

  final TimeWindow window;
  final DateTime start;
  final DateTime end;

  static DateTime _at(String hhmm, DateTime day) {
    final p = hhmm.split(':');
    return DateTime(
      day.year,
      day.month,
      day.day,
      int.tryParse(p.first) ?? 0,
      int.tryParse(p.last) ?? 0,
    );
  }

  static DateTime _endAt(TimeWindow w, DateTime day) {
    final e = _at(w.end, day);
    return e.isAfter(_at(w.start, day))
        ? e
        : e.add(const Duration(days: 1)); // a window that runs past midnight
  }

  String get range => '${window.start} – ${window.end}';
  String get label => window.label;
}

/// The first window that has not ended yet, or null when the day's windows are all over.
DayWindow? nextWindow(List<DayWindow> windows, DateTime now) {
  final sorted = [...windows]..sort((a, b) => a.start.compareTo(b.start));
  for (final w in sorted) {
    if (w.end.isAfter(now)) return w;
  }
  return null;
}

/// The one best time to show at [now] for [day]: what "Best time today" shows, and so also the "For today" row and both
/// home-screen widgets. Null when the day has none left.
TimeWindow? bestTimeAt(List<TimeWindow> best, DateTime day, DateTime now) => nextWindow([for (final w in best) DayWindow(w, day)], now)?.window;

/// The moments of [date] at which the best time changes: its start, and the end of each window that ends within it. The
/// home-screen widgets draw one picture for each.
List<DateTime> changeMoments(Iterable<TimeWindow> best, DateTime date) {
  final start = DateTime(date.year, date.month, date.day);
  final ends = {
    for (final w in best)
      if (DayWindow(w, date).end case final end when end.day == date.day) end,
  }.toList()
    ..sort();
  return [start, ...ends];
}

/// HHmm, as the widgets' picture files are named.
String slotName(DateTime at) => '${at.hour.toString().padLeft(2, '0')}${at.minute.toString().padLeft(2, '0')}';
