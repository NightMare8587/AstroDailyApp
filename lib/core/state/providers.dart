import '../help/help_desk.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../analytics/analytics.dart';
import '../api/api_client.dart';
import '../api/inbox.dart';
import '../push/push_service.dart';
import 'auth.dart';
import 'billing.dart' show isPremiumProvider;
import 'phone_country.dart';
import '../api/models.dart';
import '../api/planet_cards.dart';
import '../i18n/strings.dart';
import '../widget/widget_card.dart';
import '../../features/today/window_clock.dart' show nowProvider;
import '../widget/widget_pin.dart';

/// Overridden in main() with the real instance (and in tests with a fake one).
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError(),
);

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(session: ref.watch(sessionProvider)),
);

class Settings {
  const Settings({
    required this.lang,
    this.rashi,
    this.homePlace,
    this.cityAsked = false,
  });
  final String lang; // en or hi
  final int? rashi; // Moon sign 1..12, null until chosen
  final Place? homePlace; // null = the server's default city (New Delhi)
  final bool cityAsked; // the onboarding city step was answered or skipped

  Strings get s => Strings(lang);

  Settings copyWith({
    String? lang,
    int? rashi,
    Place? homePlace,
    bool clearHomePlace = false,
    bool? cityAsked,
  }) => Settings(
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
      if (raw != null) {
        place = Place.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      }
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

  /// [syncAccount]: also save to the account when signed in. Off when we are adopting the account's own value.
  Future<void> setLang(String lang, {bool syncAccount = true}) async {
    if (!Strings.supported.contains(lang)) return;
    state = state.copyWith(lang: lang);
    await ref.read(sharedPreferencesProvider).setString(_kLang, lang);
    final analytics = ref.read(analyticsProvider);
    analytics.userProperty('language', lang);
    if (syncAccount) {
      analytics.event(AnalyticsEvent.languageChanged, {
        'lang': lang,
      }); // not when adopting the account's own
    }
    if (syncAccount) {
      await ref.read(authProvider.notifier).pushPreferences(lang: lang);
    }
  }

  Future<void> setRashi(int rashi) async {
    if (rashi < 1 || rashi > 12) return;
    state = state.copyWith(rashi: rashi);
    await ref.read(sharedPreferencesProvider).setInt(_kRashi, rashi);
  }

  Future<void> setHomePlace(Place place, {bool syncAccount = true}) async {
    state = state.copyWith(homePlace: place, cityAsked: true);
    final p = ref.read(sharedPreferencesProvider);
    await p.setString(_kPlace, jsonEncode(place.toJson()));
    await p.setBool(_kCityAsked, true);
    if (syncAccount) {
      await ref
          .read(authProvider.notifier)
          .pushPreferences(homePlaceId: place.id);
    }
  }

  /// Back to the server's default city. Also used by "skip" in onboarding.
  Future<void> useDefaultCity() async {
    state = state.copyWith(clearHomePlace: true, cityAsked: true);
    final p = ref.read(sharedPreferencesProvider);
    await p.remove(_kPlace);
    await p.setBool(_kCityAsked, true);
    await ref.read(authProvider.notifier).pushPreferences(clearHome: true);
  }
}

final settingsProvider = NotifierProvider<SettingsController, Settings>(
  SettingsController.new,
);

/// Whether Today starts by asking for the home city: when it was never asked, and outside India for as long as there is
/// none, because the server would then use New Delhi.
final needsCityProvider = Provider<bool>((ref) {
  final settings = ref.watch(settingsProvider);
  return settings.homePlace == null && (!settings.cityAsked || ref.watch(abroadProvider));
});

/// 0 = today, 1 = tomorrow, up to 4 = four days ahead (the days after tomorrow are Premium).
class DayOffset extends Notifier<int> {
  @override
  int build() => 0;
  void set(int v) => state = v.clamp(0, 4);
}

final dayOffsetProvider = NotifierProvider<DayOffset, int>(DayOffset.new);

/// The card for today or tomorrow: the person's own chart when they are signed in with a profile, else the card
/// for their chosen Moon sign. Null until there is one or the other.
final cardProvider = FutureProvider.autoDispose<DayCard?>((ref) async {
  final settings = ref.watch(settingsProvider);
  final offset = ref.watch(dayOffsetProvider);
  final mode = ref.watch(todayModeProvider);
  final date = offset == 0 ? null : DateTime.now().add(Duration(days: offset));
  // The days after tomorrow are Premium: a free account is shown a lock there, so nothing is asked for.
  if (offset >= 2 && ref.watch(isPremiumProvider) == false) return null;
  final api = ref.watch(apiClientProvider);
  switch (mode) {
    case TodayMode.personal:
      return api.myCard(
        lang: settings.lang,
        date: date,
        placeId: settings.homePlace?.id,
      );
    case TodayMode.rashi:
      return api.rashiCard(
        rashi: settings.rashi!,
        lang: settings.lang,
        date: date,
        placeId: settings.homePlace?.id,
      );
    case TodayMode.loading:
    case TodayMode.needsSign:
      return null;
  }
});

/// The written horoscope for today or tomorrow. Only the signed-in person's own chart has one.
final dailyTextProvider = FutureProvider.autoDispose<DailyText?>(
  // A refusal because the paragraph is for paying users will not change by asking again; other failures are retried.
  retry: (count, e) => (e is ApiException && e.status == 402)
      ? null
      : ProviderContainer.defaultRetry(count, e),
  (ref) async {
    if (ref.watch(todayModeProvider) != TodayMode.personal) return null;
    final lang = ref.watch(settingsProvider).lang;
    final offset = ref.watch(dayOffsetProvider);
    final date = offset == 0
        ? null
        : DateTime.now().add(Duration(days: offset));
    return ref
        .watch(apiClientProvider)
        .dailyHoroscopeText(lang: lang, date: date);
  },
);

/// The day's five planet cards (today or tomorrow). Only the signed-in person's own chart has them.
final planetCardsProvider = FutureProvider.autoDispose<List<PlanetCard>>(
  retry: (_, _) => null,
  (ref) async {
    final lang = ref.watch(settingsProvider).lang;
    final offset = ref.watch(dayOffsetProvider);
    final date = offset == 0
        ? null
        : DateTime.now().add(Duration(days: offset));
    return ref.watch(apiClientProvider).planetCards(lang: lang, date: date);
  },
);

/// The home-screen widget, on Android. Null elsewhere (and in tests unless one is supplied).
final widgetBridgeProvider = Provider<WidgetBridge?>(
  (ref) => (!kIsWeb && Platform.isAndroid) ? AndroidWidgetBridge() : null,
);

/// Keeps the widget in step with today's card: when today's card (and later its written paragraph) arrives, the picture
/// is redrawn and handed to the widget. Only today's card, and only the person's own chart, goes to the widget.
class _PushedKey {
  String?
  key; // the day and language the planet cards were last handed to the widget for
  var stopped = false; // signed out or locked: nothing fetched before that may be drawn
  String? colour; // and whose days the "Colour and more" widget was last given
}

/// Whose "Colour and more" pictures these are, and from which day: a change of any of it means drawing them again.
String colourOwner(String? userId, DayCard card, Settings settings) =>
    '$userId|${settings.lang}|${settings.homePlace?.id}|${card.rashi}|${card.windowsLocked}';

class SwipedOnce {
  bool done = false;
}

/// Whether the "For today" row has been swiped this visit (for analytics). Made new when the app comes back.
final dailyCardsSwipedProvider = Provider<SwipedOnce>((ref) => SwipedOnce());

final _planetPushed = Provider<_PushedKey>((ref) => _PushedKey());

/// Blanks the widgets and stops their refresh (sign-out, or the paywall lock), and forgets what was handed to them, so
/// that they are filled again when the person is back, also on the same day.
void stopWidgets(WidgetRef ref) {
  final bridge = ref.read(widgetBridgeProvider);
  if (bridge == null) return;
  ref.read(_planetPushed).stopped = true;
  ref.invalidate(_planetPushed);
  ref.invalidate(widgetSyncProvider);
  unawaited(bridge.stop());
}

final widgetSyncProvider = Provider<void>((ref) {
  final bridge = ref.watch(widgetBridgeProvider);
  if (bridge == null) return;
  // Nothing is drawn for someone signed out or locked; a change of either runs this again.
  final (user, locked) = ref.watch(authProvider.select((a) => (a.user?.id, a.locked)));
  if (user == null || locked) return;
  if (ref.watch(todayModeProvider) != TodayMode.personal ||
      ref.watch(dayOffsetProvider) != 0) {
    return;
  }
  final card = ref.watch(cardProvider).value;
  if (card == null) return;
  final daily = ref.watch(dailyTextProvider).value;
  final paragraph = daily == null || daily.locked
      ? null
      : daily.text; // the widget never shows a preview
  final lang = ref.watch(settingsProvider).lang;
  unawaited(
    bridge.update(
      buildWidgetCardData(card: card, paragraph: paragraph, lang: lang, now: ref.read(nowProvider)()),
    ),
  );
  // The widget then refreshes itself in the background (with its own narrow token, not the session).
  unawaited(
    bridge.start(newToken: ref.read(apiClientProvider).widgetToken, lang: lang, owner: user),
  );
  // The "Colour and more" widget, when there is one. An older server sends no cards, and then there is nothing to ask.
  final colourOf = colourOwner(ref.read(authProvider).user?.id, card, ref.read(settingsProvider));
  final colourKey = '${card.date}|$colourOf';
  final sent = ref.read(_planetPushed);
  if (card.dailyCards.isNotEmpty && sent.colour != colourKey) {
    sent.colour = colourKey;
    final api = ref.read(apiClientProvider);
    final placeId = ref.read(settingsProvider).homePlace?.id;
    unawaited(() async {
      try {
        if (await bridge.colourWidgetPresent() &&
            await bridge.updateColour(owner: colourOf, lang: lang, fetch: () => api.dailyDays(placeId: placeId))) {
          return;
        }
      } catch (_) {} // a nicety: never break the app for it
      if (sent.colour == colourKey) sent.colour = null; // try again the next time this runs
    }());
  }
  // The "Planet card" widget too, when one is on the home screen: nothing is fetched for a widget nobody has.
  final key = '${card.date}|$lang';
  final pushed = ref.read(_planetPushed);
  if (pushed.key == key) {
    return; // the card and then the paragraph arriving both land here: fetch the planets once
  }
  pushed.key = key;
  unawaited(() async {
    try {
      if (!await bridge.planetWidgetPresent()) {
        pushed.key =
            null; // a widget added later is filled the next time this runs
        return;
      }
      final cards = await ref.read(apiClientProvider).planetCards(lang: lang);
      if (pushed.stopped) return;
      await bridge.updatePlanets(cards, card.date, lang);
    } catch (_) {} // a nicety: never break the app for it
  }());
});

/// Opens the mail app to write to support. Null where there is no mail intent (everything but Android).
final helpDeskProvider = Provider<HelpDesk?>(
  (ref) => (!kIsWeb && Platform.isAndroid) ? AndroidHelpDesk() : null,
);

/// "Add the widget to the home screen". Null where there is no widget (everything but Android).
final widgetPinnerProvider = Provider<WidgetPinner?>(
  (ref) => (!kIsWeb && Platform.isAndroid) ? AndroidWidgetPinner() : null,
);

/// Push messages. Null where there are none (everything but Android).
/// Analytics and crash reports (Firebase on Android, nothing elsewhere and in tests).
final analyticsBackendProvider = Provider<Analytics>(
  (ref) => (!kIsWeb && Platform.isAndroid)
      ? FirebaseAnalyticsService()
      : NoAnalytics(),
);

final analyticsProvider = Provider<Analytics>((ref) {
  return ConsentAnalytics(
    ref.watch(analyticsBackendProvider),
    () {
      final auth = ref.read(authProvider);
      return auth.signedIn && auth.user?.consented == true;
    },
  );
});

/// Numbered, because two taps in a row can be equal and the second must be heard too.
final pushTapsProvider = StreamProvider<(int, PushTap)>((ref) {
  var count = 0;
  final taps = ref.watch(pushServiceProvider)?.taps();
  return taps == null ? const Stream.empty() : taps.map((tap) => (count++, tap));
});

/// The bell: what was sent to this account. Empty when signed out or when the server cannot be reached.
final inboxProvider = FutureProvider.autoDispose<Inbox>((ref) async {
  if (ref.watch(authProvider).user == null) return Inbox.empty;
  try {
    return await ref.watch(apiClientProvider).inbox();
  } catch (_) {
    return Inbox.empty;
  }
});

/// A screen asked for from inside the app the way a tapped notification asks (the bell uses it); the shell opens it.
class PendingAction extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? v) => state = v;
}

final pendingActionProvider = NotifierProvider<PendingAction, String?>(
  PendingAction.new,
);

final pushForegroundProvider = StreamProvider<ForegroundPush>(
  (ref) =>
      ref.watch(pushServiceProvider)?.foreground() ??
      const Stream<ForegroundPush>.empty(),
);

final pushServiceProvider = Provider<PushService?>(
  (ref) => (!kIsWeb && Platform.isAndroid) ? FirebasePushService() : null,
);

final notificationStatusProvider = FutureProvider<bool?>((ref) async {
  final push = ref.watch(pushServiceProvider);
  return push == null ? false : push.notificationsAllowed();
});

final reportNotificationPermissionProvider = Provider<void Function(bool)>((ref) {
  return (granted) {
    ref.read(analyticsProvider).event(
      AnalyticsEvent.notificationPermission, {'granted': granted ? 1 : 0},
    );
    ref.invalidate(notificationStatusProvider);
  };
});

/// A kind of message that is on or off for this account. Turning on asks the phone for permission first.
abstract class PushSwitch extends AsyncNotifier<bool> {
  Future<bool> readOn(ApiClient api);
  Future<void> writeOn(ApiClient api, bool on);

  /// Whether opening Me re-sends this phone's token (one switch is enough; the token is the phone's, not the kind's).
  bool get refreshesToken => true;

  bool get needsPermission => true;

  String get analyticsKind;

  /// Set when the person said no to the phone's permission question.
  bool denied = false;

  @override
  Future<bool> build() async {
    final push = ref.watch(pushServiceProvider);
    if (push == null && needsPermission) return false;
    final api = ref.read(apiClientProvider);
    final on = await readOn(api);
    if (on && refreshesToken) {
      try {
        final token = await push
            ?.currentToken(); // the token can change; keep the server's copy fresh
        if (token != null) await api.registerDevice(token);
      } catch (_) {} // a failed refresh must not hide the switch
    }
    return on;
  }

  Future<void> set(bool on) async {
    final push = ref.read(pushServiceProvider);
    if (push == null && needsPermission) return;
    final api = ref.read(apiClientProvider);
    denied = false;
    final before = state;
    try {
      if (on && needsPermission) {
        final token = await push?.enable(onPermission: ref.read(reportNotificationPermissionProvider));
        if (token == null) {
          denied = true;
          ref.notifyListeners();
          return;
        }
        await api.registerDevice(token);
      }
      await writeOn(api, on);
      state = AsyncData(on);
      if (analyticsKind == 'offers') {
        ref.read(analyticsProvider).event(AnalyticsEvent.offersToggled, {'on': on ? 1 : 0});
      } else if (on && before.value != true) {
        ref.read(analyticsProvider).event(AnalyticsEvent.reminderSet, {'kind': analyticsKind});
      }
    } catch (e) {
      state = before;
      rethrow;
    }
  }
}

/// Planet change alerts.
class TransitAlerts extends PushSwitch {
  @override
  String get analyticsKind => 'transit_alerts';
  @override
  Future<bool> readOn(ApiClient api) => api.transitAlertsOn();
  @override
  Future<void> writeOn(ApiClient api, bool on) => api.setTransitAlerts(on);
}

final transitAlertsProvider = AsyncNotifierProvider<TransitAlerts, bool>(
  TransitAlerts.new,
);

/// Tips and reminders: birthday, Moon days, week preview, evening and bedtime messages (at most one a day).
class ExtraTips extends PushSwitch {
  @override
  String get analyticsKind => 'extra_tips';
  @override
  bool get refreshesToken => false;
  @override
  Future<bool> readOn(ApiClient api) => api.extraTipsOn();
  @override
  Future<void> writeOn(ApiClient api, bool on) => api.setExtraTips(on);
}

final extraTipsProvider = AsyncNotifierProvider<ExtraTips, bool>(ExtraTips.new);

/// Premium offers are an account preference, independent of phone permission.
class Offers extends PushSwitch {
  @override
  String get analyticsKind => 'offers';
  @override
  bool get refreshesToken => false;
  @override
  bool get needsPermission => false;
  @override
  Future<bool> build() async {
    if (ref.watch(authProvider.select((auth) => auth.user?.id)) == null) return false;
    return super.build();
  }

  @override
  Future<bool> readOn(ApiClient api) => api.offersOn();
  @override
  Future<void> writeOn(ApiClient api, bool on) => api.setOffers(on);
}

final offersProvider = AsyncNotifierProvider<Offers, bool>(Offers.new);

/// The weekday worship reminder ("Tuesday is Hanuman's day"). Off until the person turns it on.
class WorshipReminder extends PushSwitch {
  @override
  String get analyticsKind => 'worship';
  @override
  bool get refreshesToken => false;
  @override
  Future<bool> readOn(ApiClient api) => api.worshipOn();
  @override
  Future<void> writeOn(ApiClient api, bool on) => api.setWorship(on);
}

final worshipReminderProvider = AsyncNotifierProvider<WorshipReminder, bool>(
  WorshipReminder.new,
);

/// The daily reminder: on or off, and the time of day it comes. Turning it on asks the phone for permission first.
class DailySetting {
  const DailySetting({required this.on, required this.time});
  final bool on;
  final String time; // "07:30"
  DailySetting copyWith({bool? on, String? time}) =>
      DailySetting(on: on ?? this.on, time: time ?? this.time);
}

class DailyReminder extends AsyncNotifier<DailySetting> {
  bool denied = false; // the person said no to the phone's permission question

  @override
  Future<DailySetting> build() async {
    final push = ref.watch(pushServiceProvider);
    if (push == null) return const DailySetting(on: false, time: '07:30');
    final api = ref.read(apiClientProvider);
    final r = await api.dailyReminder();
    if (r.on) {
      try {
        final token = await push.currentToken();
        if (token != null) await api.registerDevice(token);
      } catch (_) {}
    }
    return DailySetting(on: r.on, time: r.time);
  }

  Future<void> setOn(bool on) async {
    final push = ref.read(pushServiceProvider);
    final now = state.value;
    if (push == null || now == null) return;
    final api = ref.read(apiClientProvider);
    denied = false;
    final before = state;
    try {
      if (on) {
        final token = await push.enable(onPermission: ref.read(reportNotificationPermissionProvider));
        if (token == null) {
          denied = true;
          ref.notifyListeners();
          return;
        }
        await api.registerDevice(token);
      }
      await api.setDailyReminder(on: on);
      state = AsyncData(now.copyWith(on: on));
      if (on && !now.on) {
        ref.read(analyticsProvider).event(AnalyticsEvent.reminderSet, {'kind': 'daily'});
      }
    } catch (e) {
      state = before;
      rethrow;
    }
  }

  Future<void> setTime(String time) async {
    final now = state.value;
    if (now == null) return;
    await ref.read(apiClientProvider).setDailyReminder(time: time);
    state = AsyncData(now.copyWith(time: time));
    if (now.on && time != now.time) {
      ref.read(analyticsProvider).event(AnalyticsEvent.reminderSet, {'kind': 'daily'});
    }
  }
}

final dailyReminderProvider =
    AsyncNotifierProvider<DailyReminder, DailySetting>(DailyReminder.new);

/// Notifications are on by default for a new account, but a phone only gets them once its owner says yes to the phone's
/// own question. Ask once, when a notification feature is on. On later launches, refresh the registration if
/// Android already allows notifications so existing tokens also get the current capabilities.
Future<void> askForPushOnce(WidgetRef ref, {bool quickAsk = false}) async {
  const flag = 'push_prompted';
  final push = ref.read(pushServiceProvider);
  final prefs = ref.read(sharedPreferencesProvider);
  if (push == null) return;
  final user = ref.read(authProvider).user;
  if (user == null || !user.consented) return;
  try {
    final api = ref.read(apiClientProvider);
    if (prefs.getBool(flag) == true) {
      final token = await push.currentToken();
      if (token != null && ref.context.mounted && ref.read(authProvider).user?.id == user.id) {
        await api.registerDevice(token);
      }
      return;
    }
    if (!quickAsk) {
      final daily = await ref.read(dailyReminderProvider.future);
      if (!daily.on && !await api.transitAlertsOn()) return;
    }
    if (!ref.context.mounted) return;
    final reportPermission = ref.read(reportNotificationPermissionProvider);
    await prefs.setBool(flag, true);
    final token = await push.enable(onPermission: reportPermission); // the phone's permission question
    if (token != null && ref.context.mounted && ref.read(authProvider).user?.id == user.id) {
      await api.registerDevice(token);
    }
  } catch (_) {}
}
