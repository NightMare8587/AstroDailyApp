import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/calendar.dart';
import '../api/kundli.dart';
import '../api/models.dart';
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

/// The calendar for one month, (year, month).
final calendarProvider = FutureProvider.autoDispose.family<CalendarMonth, (int, int)>((ref, ym) {
  return ref.watch(apiClientProvider).calendarMonth(ym.$1, ym.$2);
});
