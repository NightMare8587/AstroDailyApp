import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/day_window.dart';
import '../../core/i18n/strings.dart';

export '../../core/api/day_window.dart';

/// The current moment. One place to ask, so a test can fix the time of day.
final nowProvider = Provider<DateTime Function()>((ref) => DateTime.now);

enum WindowPhase { done, now, next, later }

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
