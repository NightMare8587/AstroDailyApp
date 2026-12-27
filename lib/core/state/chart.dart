import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart' show ApiException;
import '../api/calendar.dart';
import '../api/kundli.dart';
import '../api/love.dart';
import '../api/match.dart';
import '../api/models.dart';
import '../api/muhurta.dart';
import 'providers.dart';

/// The person's own birth profile: the one labelled "Me", else the first.
BirthProfile? primaryProfile(List<BirthProfile> profiles) {
  if (profiles.isEmpty) return null;
  return profiles.firstWhere((p) => p.label == 'Me', orElse: () => profiles.first);
}

/// The birth chart for a saved profile (only asked for when its birth time is known).
final kundliProvider = FutureProvider.autoDispose.family<Kundli, String>((ref, profileId) => ref.watch(apiClientProvider).kundli(profileId));

/// 'north' (diamond) or 'south' (square): how the chart is drawn. Remembered on the phone.
class ChartStyleController extends Notifier<String> {
  static const _key = 'chart_style';

  @override
  String build() {
    final saved = ref.watch(sharedPreferencesProvider).getString(_key);
    return saved == 'south' ? 'south' : 'north';
  }

  Future<void> set(String style) async {
    if (style != 'north' && style != 'south') return;
    state = style;
    await ref.read(sharedPreferencesProvider).setString(_key, style);
  }
}

final chartStyleProvider = NotifierProvider<ChartStyleController, String>(ChartStyleController.new);

/// Which chart is shown on the Chart scheme page: rashi, moon, navamsa, saptamsa or dashamsa. Remembered on the phone.
class ChartKindController extends Notifier<String> {
  static const _key = 'chart_kind';

  @override
  String build() {
    final saved = ref.watch(sharedPreferencesProvider).getString(_key);
    return _kinds.contains(saved) ? saved! : 'rashi';
  }

  static const _kinds = ['rashi', 'moon', 'navamsa', 'saptamsa', 'dashamsa'];

  Future<void> set(String kind) async {
    if (!_kinds.contains(kind)) return;
    state = kind;
    await ref.read(sharedPreferencesProvider).setString(_key, kind);
  }
}

final chartKindProvider = NotifierProvider<ChartKindController, String>(ChartKindController.new);

/// The calendar for one month, (year, month).
final calendarProvider = FutureProvider.autoDispose.family<CalendarMonth, (int, int)>((ref, ym) {
  return ref.watch(apiClientProvider).calendarMonth(ym.$1, ym.$2);
});

/// The written love and partnership reading for the signed-in person's own chart (built once by the server).
final loveReadingProvider = FutureProvider.autoDispose<LoveReading>(retry: (_, _) => null, (ref) {
  final lang = ref.watch(settingsProvider).lang;
  return ref.watch(apiClientProvider).loveReading(lang: lang);
});

/// The match between the signed-in person and one other saved profile: (the other person's profile id, swapped).
final matchProvider = FutureProvider.autoDispose.family<MatchResult, (String, bool)>(retry: (_, _) => null, (ref, key) {
  return ref.watch(apiClientProvider).matchWith(key.$1, swap: key.$2);
});

/// The written summary of that match, built once by the server.
final matchSummaryProvider = FutureProvider.autoDispose.family<String, (String, bool)>(retry: (_, _) => null, (ref, key) {
  return ref.watch(apiClientProvider).matchSummary(key.$1, lang: ref.watch(settingsProvider).lang, swap: key.$2);
});

/// Another chart (Moon chart, Navamsa, D7, D10) of a saved profile, with a reading for each planet: (profile id, kind).
final chartKindDataProvider = FutureProvider.autoDispose.family<ChartKindData, (String, String)>(retry: (_, _) => null, (ref, key) {
  return ref.watch(apiClientProvider).chartKind(key.$1, key.$2);
});

/// Whose chart the Chart tab shows: a saved profile's id, or null for the signed-in person's own.
class ChartProfileController extends Notifier<String?> {
  @override
  String? build() => null;
  void select(String? id) => state = id;
}

final chartProfileProvider = NotifierProvider<ChartProfileController, String?>(ChartProfileController.new);

/// How a refused request for a paying feature is told apart from a failure: asking again will not change it.
Duration? _retryUnlessPremium(int count, Object e) => (e is ApiException && e.status == 402) ? null : ProviderContainer.defaultRetry(count, e);

/// The ratings of one month for a task, to colour the date strip and the month calendar: (task id, year, month).
final muhurtaMonthProvider = FutureProvider.autoDispose.family<List<MuhurtaDay>, (String, int, int)>(retry: _retryUnlessPremium, (ref, key) {
  final days = DateTime(key.$2, key.$3 + 1, 0).day;
  final where = ref.watch(muhurtaWhereProvider);
  return ref.watch(apiClientProvider).muhurta(key.$1, start: DateTime(key.$2, key.$3, 1), days: days, placeId: where.place?.id, direction: key.$1 == 'travel' ? where.direction : null);
});

/// One day in full for a task: (task id, date).
final muhurtaDayProvider = FutureProvider.autoDispose.family<MuhurtaDetail, (String, DateTime)>(retry: _retryUnlessPremium, (ref, key) {
  final where = ref.watch(muhurtaWhereProvider);
  return ref.watch(apiClientProvider).muhurtaDay(key.$1, key.$2, placeId: where.place?.id, direction: key.$1 == 'travel' ? where.direction : null);
});

final muhurtaPreviewProvider = FutureProvider.autoDispose.family<MuhurtaPreview, String>(
  (ref, task) {
    final where = ref.watch(muhurtaWhereProvider);
    return ref.watch(apiClientProvider).muhurtaPreview(
      task,
      placeId: where.place?.id,
      direction: task == 'travel' ? where.direction : null,
    );
  },
  retry: (_, _) => null,
);

/// Where the event happens (null: the home city) and, for a journey, which way it goes. Lives while the Muhurta page is open.
class MuhurtaWhere {
  const MuhurtaWhere({this.place, this.direction});
  final Place? place;
  final String? direction; // east | south | west | north
}

class MuhurtaWhereController extends Notifier<MuhurtaWhere> {
  @override
  MuhurtaWhere build() => const MuhurtaWhere();
  void setPlace(Place? p) => state = MuhurtaWhere(place: p, direction: state.direction);
  void setDirection(String? d) => state = MuhurtaWhere(place: state.place, direction: d);
}

final muhurtaWhereProvider = NotifierProvider.autoDispose<MuhurtaWhereController, MuhurtaWhere>(MuhurtaWhereController.new);

/// "Is this date good for this?": (activity id, date). The home city is used, as in the Muhurta page.
final dateCheckProvider = FutureProvider.autoDispose.family<DateCheck, (String, DateTime)>(retry: _retryUnlessPremium, (ref, key) {
  return ref.watch(apiClientProvider).dateCheck(key.$1, key.$2, placeId: ref.watch(muhurtaWhereProvider).place?.id);
});
