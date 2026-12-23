import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/models.dart';
import '../../core/i18n/strings.dart';

/// The current moment. One place to ask, so a test can fix the time of day.
final nowProvider = Provider<DateTime Function()>((ref) => DateTime.now);

enum WindowPhase { done, now, next, later }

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

WindowPhase phaseOf(DayWindow w, DateTime now, DayWindow? next) {
  if (!w.end.isAfter(now)) return WindowPhase.done;
  if (!w.start.isAfter(now)) return WindowPhase.now;
  return identical(w, next) ? WindowPhase.next : WindowPhase.later;
}

/// "2 h 20 min", "45 min" (hours and minutes in the app's language).
String durationLabel(Duration d, Strings s) {
  final mins = d.inMinutes < 1 ? 1 : d.inMinutes;
  final h = mins ~/ 60;
  final m = mins % 60;
  if (h == 0) return '$m ${s.unitMin}';
  return m == 0 ? '$h ${s.unitHour}' : '$h ${s.unitHour} $m ${s.unitMin}';
}

/// How far along the wait is: from a fixed morning start to the window's opening, 0 to 1 (1 once it is open).
double waitProgress(DayWindow w, DateTime now) {
  final from = DateTime(w.start.year, w.start.month, w.start.day, 6);
  if (!w.start.isAfter(now)) return 1;
  final total = w.start.difference(from).inMinutes;
  if (total <= 0) return 0;
  return (now.difference(from).inMinutes / total).clamp(0.0, 1.0);
}

/// A stable id for a window's reminder: the day and its place in the day's list.
int reminderIdFor(DayWindow w, int index) =>
    w.start.month * 10000 + w.start.day * 100 + index;
