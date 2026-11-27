import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../i18n/strings.dart';

/// Overridden in main() with the real instance (and in tests with a fake one).
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError());

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());

class Settings {
  const Settings({required this.lang, this.rashi, this.homePlace, this.cityAsked = false});
  final String lang; // en or hi
  final int? rashi; // Moon sign 1..12, null until chosen
  final Place? homePlace; // null = the server's default city (New Delhi)
  final bool cityAsked; // the onboarding city step was answered or skipped

  Strings get s => Strings(lang);

  Settings copyWith({String? lang, int? rashi, Place? homePlace, bool clearHomePlace = false, bool? cityAsked}) => Settings(
        lang: lang ?? this.lang,
        rashi: rashi ?? this.rashi,
        homePlace: clearHomePlace ? null : (homePlace ?? this.homePlace),
        cityAsked: cityAsked ?? this.cityAsked,
      );
}

class SettingsController extends Notifier<Settings> {
  static const _kLang = 'lang';
  static const _kRashi = 'rashi';
  static const _kPlace = 'home_place';
  static const _kCityAsked = 'city_asked';

  @override
  Settings build() {
    final p = ref.watch(sharedPreferencesProvider);
    final lang = p.getString(_kLang);
    final rashi = p.getInt(_kRashi);
    Place? place;
    try {
      final raw = p.getString(_kPlace);
      if (raw != null) place = Place.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      place = null; // a damaged saved value must never stop the app starting
    }
    return Settings(
      lang: Strings.supported.contains(lang) ? lang! : 'en',
      rashi: (rashi != null && rashi >= 1 && rashi <= 12) ? rashi : null,
      homePlace: place,
      cityAsked: place != null || (p.getBool(_kCityAsked) ?? false),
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

  Future<void> setHomePlace(Place place) async {
    state = state.copyWith(homePlace: place, cityAsked: true);
    final p = ref.read(sharedPreferencesProvider);
    await p.setString(_kPlace, jsonEncode(place.toJson()));
    await p.setBool(_kCityAsked, true);
  }

  /// Back to the server's default city. Also used by "skip" in onboarding.
  Future<void> useDefaultCity() async {
    state = state.copyWith(clearHomePlace: true, cityAsked: true);
    final p = ref.read(sharedPreferencesProvider);
    await p.remove(_kPlace);
    await p.setBool(_kCityAsked, true);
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
  return ref.watch(apiClientProvider).rashiCard(
    rashi: rashi,
    lang: settings.lang,
    date: date,
    placeId: settings.homePlace?.id,
  );
});
