import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:intl/date_symbol_data_local.dart';
import 'package:workmanager/workmanager.dart';

import '../api/daily_cards.dart';
import '../config.dart';
import 'colour_widget_card.dart';
import 'planet_widget_card.dart';
import 'widget_card.dart';
import 'widget_store.dart';

const _task = 'astrodaily-widget-refresh';
const _taskName = 'refreshWidget';
const _every = Duration(hours: 3);
const _renewAfter = Duration(days: 7);

/// The widget's own token, kept apart from the session. It can read one card and nothing else, so the background job
/// never touches the session's rotating refresh token (reusing a used one would sign the person out everywhere).
class WidgetConfig {
  const WidgetConfig({required this.token, required this.lang, required this.issuedAt, this.owner});
  final String? owner; // whose token it is: another person signing in must never keep using it
  final String token;
  final String lang;
  final DateTime issuedAt;

  Map<String, dynamic> toJson() => {'t': token, 'l': lang, 'i': issuedAt.toUtc().toIso8601String(), 'u': ?owner};

  static WidgetConfig? fromJson(Map<String, dynamic> j) {
    final t = j['t'], l = j['l'], i = DateTime.tryParse('${j['i']}');
    if (t is! String || l is! String || i == null) return null;
    return WidgetConfig(token: t, lang: l, issuedAt: i, owner: j['u'] is String ? j['u'] as String : null);
  }

  WidgetConfig withLang(String l) => WidgetConfig(token: token, lang: l, issuedAt: issuedAt, owner: owner);
}

abstract class WidgetConfigStore {
  Future<WidgetConfig?> read();
  Future<void> write(WidgetConfig c);
  Future<void> clear();
}

class SecureWidgetConfigStore implements WidgetConfigStore {
  SecureWidgetConfigStore([FlutterSecureStorage? s]) : _s = s ?? const FlutterSecureStorage();
  final FlutterSecureStorage _s;
  static const _key = 'astrodaily_widget';

  @override
  Future<WidgetConfig?> read() async {
    try {
      final raw = await _s.read(key: _key);
      return raw == null ? null : WidgetConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(WidgetConfig c) => _s.write(key: _key, value: jsonEncode(c.toJson()));

  @override
  Future<void> clear() => _s.delete(key: _key);
}

/// Whether the widget token must be asked for again: none yet, or it is a week old (it lasts a month).
bool needsNewWidgetToken(WidgetConfig? c, DateTime now) => c == null || now.toUtc().difference(c.issuedAt) > _renewAfter;

/// What the background job does with the server's answer.
enum RefreshOutcome { drawn, signedOut, retry }

/// Puts what was drawn where the widget reads it.
typedef SaveWidget = Future<void> Function();

/// Saves only while the same sign-in is there: asking and drawing take a while, and a sign-out in the meantime, or
/// during the save itself, must leave none of the person's pictures behind.
Future<bool> _saveForSameSignIn(WidgetConfigStore store, WidgetConfig config, SaveWidget save, Future<void> Function() clear) async {
  Future<bool> same() async => (await store.read())?.token == config.token;
  if (!await same()) return false;
  await save();
  if (await same()) return true;
  await clear();
  return false;
}

/// One background refresh: ask for today's card with the widget token, draw it, hand it to the widget. [fetch] and
/// [draw] are parameters so this can be tested without a phone.
Future<RefreshOutcome> refreshWidgetOnce({
  required WidgetConfigStore store,
  required Future<http.Response> Function(String token, String lang) fetch,
  required Future<SaveWidget> Function(WidgetCardData data) draw,
  required Future<void> Function() clearWidget,
}) async {
  final config = await store.read();
  if (config == null) return RefreshOutcome.signedOut;
  final http.Response r;
  try {
    r = await fetch(config.token, config.lang);
  } catch (_) {
    return RefreshOutcome.retry; // no connection: try again later
  }
  if (r.statusCode == 401 || r.statusCode == 402 || r.statusCode == 403 || r.statusCode == 404) {
    // Signed out, token revoked or expired, trial over behind the hard paywall, or no birth details: nothing to show, so do not keep a stale card.
    // Unless someone has signed in meanwhile: this answer is not about them.
    final now = await store.read();
    if (now != null && now.token != config.token) return RefreshOutcome.retry;
    await store.clear();
    await clearWidget();
    return RefreshOutcome.signedOut;
  }
  if (r.statusCode != 200) return RefreshOutcome.retry;
  final WidgetCardData data;
  try {
    data = widgetCardDataFromServer(jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>, config.lang);
  } catch (_) {
    return RefreshOutcome.retry;
  }
  if (await _saveForSameSignIn(store, config, await draw(data), clearWidget)) return RefreshOutcome.drawn;
  return await store.read() == null ? RefreshOutcome.signedOut : RefreshOutcome.retry;
}

/// One background refresh of the "Planet card" widget, only when there is one on the home screen. Anything but a good
/// answer leaves what is there; no birth time (409) blanks it. [fetch] and the others are parameters so this can be
/// tested without a phone.
Future<void> refreshPlanetWidgetOnce({
  required WidgetConfigStore store,
  required Future<bool> Function() present,
  required Future<http.Response> Function(String token, String lang) fetch,
  required Future<SaveWidget> Function(List<PlanetWidgetCard> cards, String isoDate) draw,
  required Future<void> Function() clear,
}) async {
  final config = await store.read();
  if (config == null || !await present()) return;
  final http.Response r;
  try {
    r = await fetch(config.token, config.lang);
  } catch (_) {
    return;
  }
  if (r.statusCode == 409) return clear();
  if (r.statusCode != 200) return;
  try {
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    await _saveForSameSignIn(store, config, await draw(planetWidgetCardsFromServer(j, config.lang), j['date'] as String), clear);
  } catch (_) {
    return;
  }
}

/// One background refresh of the "Colour and more" widget, only when there is one on the home screen. Anything but a
/// good answer leaves what is there: each picture has its date, so an old one is never shown as today's.
Future<void> refreshColourWidgetOnce({
  required WidgetConfigStore store,
  required Future<bool> Function() present,
  required Future<http.Response> Function(String token) fetch,
  required Future<SaveWidget> Function(List<ColourWidgetData> days) draw,
  required Future<void> Function() clear,
}) async {
  final config = await store.read();
  if (config == null || !await present()) return;
  try {
    final r = await fetch(config.token);
    if (r.statusCode != 200) return;
    final days = colourWidgetDays(DailyDay.listFrom(jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>), config.lang);
    await _saveForSameSignIn(store, config, await draw(days), clear);
  } catch (_) {
    return;
  }
}

/// The fonts the app ships, loaded by hand: the background job has no app UI, so nothing else loads them.
Future<void> loadAppFonts() async {
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in manifest) {
    final loader = FontLoader(family['family'] as String);
    for (final f in family['fonts'] as List) {
      loader.addFont(rootBundle.load(f['asset'] as String));
    }
    await loader.load();
  }
}

/// The entry point WorkManager starts in the background.
@pragma('vm:entry-point')
void widgetCallbackDispatcher() {
  Workmanager().executeTask((task, input) async {
    WidgetsFlutterBinding.ensureInitialized();
    try {
      await loadAppFonts();
      await initializeDateFormatting(); // the background job has none of the app's startup, so weekday and month names need this
      final outcome = await refreshWidgetOnce(
        store: SecureWidgetConfigStore(),
        fetch: (token, lang) => http.get(Uri.parse('${AppConfig.apiBaseUrl}/v1/widget/card?lang=$lang'), headers: {'Authorization': 'Bearer $token'}).timeout(const Duration(seconds: 60)),
        draw: (data) async {
          final pictures = await renderDayWidget(data);
          return () => WidgetStore.save(pictures, data.isoDate);
        },
        clearWidget: WidgetStore.clear,
      );
      if (outcome == RefreshOutcome.drawn) {
        await refreshPlanetWidgetOnce(
          store: SecureWidgetConfigStore(),
          present: WidgetStore.planetWidgetPresent,
          fetch: (token, lang) => http.get(Uri.parse('${AppConfig.apiBaseUrl}/v1/widget/planets?lang=$lang'), headers: {'Authorization': 'Bearer $token'}).timeout(const Duration(seconds: 90)),
          draw: (cards, iso) async {
            final pictures = [for (final c in cards) await renderPlanetWidgetCard(c)];
            return () => WidgetStore.savePlanets(pictures, iso);
          },
          clear: WidgetStore.clearPlanets,
        );
        await refreshColourWidgetOnce(
          store: SecureWidgetConfigStore(),
          present: WidgetStore.colourWidgetPresent,
          fetch: (token) => http.get(Uri.parse('${AppConfig.apiBaseUrl}/v1/widget/daily'), headers: {'Authorization': 'Bearer $token'}).timeout(const Duration(seconds: 60)),
          draw: (days) async {
            final pictures = {for (final d in days) d.name: await renderColourWidgetCard(d)};
            return () => WidgetStore.saveColour(pictures);
          },
          clear: WidgetStore.clearColour,
        );
      }
      if (outcome == RefreshOutcome.signedOut) await Workmanager().cancelByUniqueName(_task);
      return outcome != RefreshOutcome.retry;
    } catch (e) {
      debugPrint('widget refresh failed: $e');
      return false;
    }
  });
}

/// Turns the background refresh on and off. Android only.
class WidgetBackground {
  WidgetBackground({WidgetConfigStore? store}) : _store = store ?? SecureWidgetConfigStore();
  final WidgetConfigStore _store;

  static Future<void> initialize() => Workmanager().initialize(widgetCallbackDispatcher);

  var _stops = 0; // a token still on its way when the person signed out must not be kept

  /// Makes sure there is a widget token of [owner]'s (asking for one when needed) and a repeating job. Cheap to call often.
  Future<void> start({required Future<String> Function() newToken, required String lang, String? owner}) async {
    final stops = _stops;
    var c = await _store.read();
    if (c != null && c.owner != owner) {
      await _store.clear(); // someone else's, or from before it was noted: never used again
      c = null;
    }
    if (needsNewWidgetToken(c, DateTime.now())) {
      c = WidgetConfig(token: await newToken(), lang: lang, issuedAt: DateTime.now().toUtc(), owner: owner);
      if (stops != _stops) return;
      await _store.write(c);
    } else if (c!.lang != lang) {
      c = c.withLang(lang); // the job draws in the language the app is in
      await _store.write(c);
    }
    if (stops == _stops) {
      await Workmanager().registerPeriodicTask(
        _task,
        _taskName,
        frequency: _every,
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
        constraints: Constraints(networkType: NetworkType.connected),
      );
    }
    if (stops != _stops) await _store.clear();
  }

  Future<void> stop() async {
    _stops++;
    // Each on its own: a step that fails must not leave the person's pictures on the home screen.
    for (final step in [_store.clear, () => Workmanager().cancelByUniqueName(_task), WidgetStore.clear]) {
      try {
        await step();
      } catch (e) {
        debugPrint('widget stop step failed: $e');
      }
    }
  }
}
