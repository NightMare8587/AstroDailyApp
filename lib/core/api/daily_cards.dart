import 'day_window.dart';
import 'models.dart' show Named, TimeWindow;

/// One "For today" card, worked out by the server: one instruction and a small line.
class DailyCard {
  const DailyCard({required this.kind, required this.title, required this.note, required this.value, this.swatch, this.window});
  final String kind; // colour | good_time | food | travel | hair
  final Named title, note;
  final Named value; // the short form, for the widget
  final String? swatch; // the colour card only
  final TimeWindow? window; // the good_time cards only: one for each of the day's good times

  static const kinds = {'colour', 'good_time', 'food', 'travel', 'hair'};

  /// The cards in a server list, in its order. They are an extra: anything missing or unexpected is left out, so it can
  /// never break what it came with.
  static List<DailyCard> listFrom(Object? json) {
    if (json is! List) return const [];
    final out = <DailyCard>[];
    for (final c in json) {
      try {
        final j = c as Map<String, dynamic>;
        Named named(String k) => Named.fromJson(j[k] as Map<String, dynamic>);
        final kind = j['kind'] as String;
        final window = kind == 'good_time' ? TimeWindow(label: kind, start: j['start'] as String, end: j['end'] as String) : null;
        if (kinds.contains(kind)) out.add(DailyCard(kind: kind, title: named('title'), note: named('note'), value: named('value'), swatch: j['swatch'] as String?, window: window));
      } catch (_) {}
    }
    return out;
  }
}

/// The cards to show at [now] for [day]: of the good times only the one "Best time today" shows then, and none when
/// they are over.
List<DailyCard> cardsAt(List<DailyCard> cards, DateTime day, DateTime now) {
  final best = bestTimeAt([for (final c in cards) if (c.window != null) c.window!], day, now);
  return [for (final c in cards) if (c.window == null || identical(c.window, best)) c];
}

/// The cards of one date.
class DailyDay {
  const DailyDay({required this.date, required this.cards});
  final String date; // yyyy-MM-dd
  final List<DailyCard> cards;

  static List<DailyDay> listFrom(Map<String, dynamic> j) => [
        for (final d in j['days'] as List)
          DailyDay(date: (d as Map<String, dynamic>)['date'] as String, cards: DailyCard.listFrom(d['cards'])),
      ];
}
