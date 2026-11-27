import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../i18n/strings.dart';

/// Overridden in main() with the real instance (and in tests with a fake one).
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError());

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());

class Settings {
  const Settings({required this.lang, this.rashi});
  final String lang; // en or hi
  final int? rashi; // Moon sign 1..12, null until chosen

  Strings get s => Strings(lang);

  Settings copyWith({String? lang, int? rashi}) => Settings(lang: lang ?? this.lang, rashi: rashi ?? this.rashi);
}

class SettingsController extends Notifier<Settings> {
  static const _kLang = 'lang';
  static const _kRashi = 'rashi';

  @override
  Settings build() {
    final p = ref.watch(sharedPreferencesProvider);
    final lang = p.getString(_kLang);
    final rashi = p.getInt(_kRashi);
    return Settings(
      lang: Strings.supported.contains(lang) ? lang! : 'en',
      rashi: (rashi != null && rashi >= 1 && rashi <= 12) ? rashi : null,
    );
  }

  Future<void> setLang(String lang) async {
    if (!Strings.supported.contains(lang)) return;
    state = state.copyWith(lang: lang);
    await ref.read(sharedPreferencesProvider).setString(_kLang, lang);
  }

  Future<void> setRashi(int rashi) async {
    if (rashi < 1 || rashi > 12) return;
    state = state.copyWith(rashi: rashi);
    await ref.read(sharedPreferencesProvider).setInt(_kRashi, rashi);
  }
}

final settingsProvider = NotifierProvider<SettingsController, Settings>(SettingsController.new);

/// 0 = today, 1 = tomorrow.
class DayOffset extends Notifier<int> {
  @override
  int build() => 0;
  void set(int v) => state = v.clamp(0, 1);
}

final dayOffsetProvider = NotifierProvider<DayOffset, int>(DayOffset.new);

/// The card for the chosen Moon sign, language and day. Null until a Moon sign is chosen.
final cardProvider = FutureProvider.autoDispose<DayCard?>((ref) async {
  final settings = ref.watch(settingsProvider);
  final offset = ref.watch(dayOffsetProvider);
  final rashi = settings.rashi;
  if (rashi == null) return null;
  final date = offset == 0 ? null : DateTime.now().add(Duration(days: offset));
  return ref.watch(apiClientProvider).rashiCard(rashi: rashi, lang: settings.lang, date: date);
});
