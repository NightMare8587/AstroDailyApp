import 'dart:async';

import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/api/sky.dart';
import 'package:astrodaily/core/i18n/strings.dart';
import 'package:astrodaily/core/state/billing.dart';
import 'package:astrodaily/features/ask/ask_screen.dart';
import 'package:astrodaily/features/premium/offer_paywall_page.dart';
import 'package:astrodaily/features/sky/sky_locator.dart';
import 'package:astrodaily/features/sky/sky_sensor.dart';
import 'package:astrodaily/features/sky/solar_model.dart';
import 'package:astrodaily/features/sky/solar_page.dart';
import 'package:astrodaily/features/sky/solar_web.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'helpers.dart';

const me = BirthProfile(id: 'p1', label: 'Me', birthDate: '1990-05-15', birthTime: '10:00', placeName: 'Pune, Maharashtra');

class FakeSolarWeb implements SolarWebController {
  FakeSolarWeb(this.callbacks);
  final SolarWebCallbacks callbacks;
  final configs = <SolarConfig>[];
  int pauses = 0;
  int resumes = 0;
  int reloads = 0;
  bool disposed = false;
  bool backResult = false;
  final locations = <SolarLocation?>[];
  final sensors = <SkyOrientation>[];

  @override
  Widget build(BuildContext context) => const SizedBox(key: ValueKey('solar-fake-web'));

  @override
  Future<void> setLocation(SolarLocation? location) async => locations.add(location);

  @override
  Future<void> setSensor(SkyOrientation orientation) async => sensors.add(orientation);

  @override
  Future<bool> handleBack() async => backResult;

  @override
  Future<void> configure(SolarConfig config) async => configs.add(config);

  @override
  Future<void> pause() async => pauses++;

  @override
  Future<void> resume() async => resumes++;

  @override
  Future<void> reload() async => reloads++;

  @override
  void dispose() => disposed = true;

  void send(String raw) => callbacks.onMessage(raw);

  void fail() => callbacks.onFailed();
}

class FakeSkyLocator implements SkyLocator {
  FakeSkyLocator(this.result);
  SolarLocation? result;
  int calls = 0;
  @override
  Future<SolarLocation?> coarse() async {
    calls++;
    return result;
  }
}

class FakeSkySensor implements SkySensor {
  StreamController<SkyOrientation>? controller;
  int listens = 0;
  int cancels = 0;

  @override
  Stream<SkyOrientation> watch() {
    controller = StreamController<SkyOrientation>(
      onListen: () => listens++,
      onCancel: () => cancels++,
    );
    return controller!.stream;
  }
}

Future<FakeSolarWeb> openSolar(
  WidgetTester tester, {
  FakeApi? api,
  Map<String, Object> prefs = const {'rashi': 4},
  List<Override> overrides = const [],
}) async {
  FakeSolarWeb? created;
  final a = api ?? FakeApi();
  if (a.profiles.isEmpty) a.profiles.add(me);
  await pumpApp(tester, api: a, prefs: prefs, overrides: [
    solarWebFactoryProvider.overrideWithValue((callbacks) {
      final web = FakeSolarWeb(callbacks);
      created = web;
      return web;
    }),
    ...overrides,
  ]);
  await tapKey(tester, const ValueKey('sky-entry'));
  final entry = find.byKey(const ValueKey('solar-entry'));
  await tester.ensureVisible(entry);
  await tester.tap(entry);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  return created!;
}

void main() {
  setUpAll(() async => initializeDateFormatting());

  test('moon sign conversion, config, messages, ask topic and navigation rules', () {
    expect(solarMoonSign(null), isNull);
    expect(solarMoonSign(1), 0);
    expect(solarMoonSign(12), 11);
    expect(solarMoonSign(0), isNull);
    expect(solarMoonSign(13), isNull);

    const config = SolarConfig(language: 'hi', moonSign: 3, premium: true);
    expect(config.toJson(), {'language': 'hi', 'moonSign': 3, 'premium': true});
    expect(config, const SolarConfig(language: 'hi', moonSign: 3, premium: true));
    expect(config == const SolarConfig(language: 'en', moonSign: 3, premium: true), isFalse);

    expect(parseSolarMessage('{"type":"ready"}'), isA<SolarReady>());
    expect(parseSolarMessage('{"type":"failed","reason":"webgl"}'), isA<SolarFailed>());
    expect((parseSolarMessage('{"type":"premium","control":"play"}') as SolarPremium).control, 'play');
    final ask = parseSolarMessage('{"type":"ask","body":"Venus","date":"2026-12-25"}') as SolarAsk;
    expect((ask.body, ask.date), ('Venus', '2026-12-25'));
    final starAsk = parseSolarMessage('{"type":"ask","body":"vega","date":"2026-12-25","label":"Abhijit (Vega)","note":"fact"}') as SolarAsk;
    expect((starAsk.label, starAsk.note), ('Abhijit (Vega)', 'fact'));
    expect(parseSolarMessage('{"type":"where"}'), isA<SolarWhere>());
    expect(parseSolarMessage('{"type":"where_tap"}'), isA<SolarWhereTap>());
    expect(parseSolarMessage('{"type":"pick_city"}'), isA<SolarPickCity>());
    expect((parseSolarMessage('{"type":"need_sensor","active":true}') as SolarNeedSensor).active, isTrue);
    expect((parseSolarMessage('{"type":"need_sensor","active":false}') as SolarNeedSensor).active, isFalse);
    expect(parseSolarMessage('{"type":"haptic"}'), isA<SolarHaptic>());
    final layer = parseSolarMessage('{"type":"layer","layer":"stars","on":false}') as SolarLayerChange;
    expect((layer.layer, layer.on), ('stars', false));
    expect(parseSolarMessage('not json'), isA<SolarUnknown>());
    expect(parseSolarMessage('{"type":"other"}'), isA<SolarUnknown>());

    final topic = solarAskTopic(body: 'Venus', date: '2026-12-25', s: const Strings('en'))!;
    expect(topic.source, 'planet');
    expect(topic.label, 'Venus, 25 Dec');
    expect(topic.note, contains('Venus'));
    expect(topic.note, contains('2026-12-25'));
    expect(topic.starters, isNotEmpty);
    expect(solarAskTopic(body: 'Venus', date: '2026-12-25', s: const Strings('hi'))!.label, 'शुक्र, 25 दिस॰');
    expect(solarAskTopic(body: 'Earth', date: '2026-12-25', s: const Strings('en')), isNull);
    expect(solarAskTopic(body: 'Uranus', date: '2026-12-25', s: const Strings('en')), isNull);
    final starTopic = solarAskTopic(body: 'vega', date: '2026-12-25', s: const Strings('en'), label: 'Abhijit (Vega)', note: 'A bright star in Lyra.')!;
    expect(starTopic.source, 'planet');
    expect(starTopic.label, 'Abhijit (Vega), 25 Dec');
    expect(starTopic.note, 'A bright star in Lyra.');

    expect(allowSolarNavigation('about:blank'), isTrue);
    expect(allowSolarNavigation('file:///android_asset/flutter_assets/assets/solar/index.html'), isTrue);
    expect(allowSolarNavigation('file:///tmp/index.html'), isFalse);
    expect(allowSolarNavigation('https://example.com'), isFalse);
    expect(allowSolarNavigation('mailto:help@example.com'), isFalse);
  });

  testWidgets('a free account gets today’s sky and the converted moon sign', (tester) async {
    final api = FakeApi()..sub = const Subscription(premium: false);
    final web = await openSolar(tester, api: api);
    expect(find.byKey(const ValueKey('solar-page')), findsOneWidget);
    expect(find.byKey(const ValueKey('solar-loading')), findsOneWidget);
    expect(web.configs.last, const SolarConfig(language: 'en', moonSign: 1, premium: false));
    expect(analyticsLog.events, contains('solar_open {source: sky}'));

    web.send('{"type":"ready"}');
    await tester.pump();
    expect(find.byKey(const ValueKey('solar-loading')), findsNothing);
    expect(find.byKey(const ValueKey('solar-fake-web')), findsOneWidget);
  });

  testWidgets('the card on Today opens the solar view directly', (tester) async {
    await pumpApp(tester, api: FakeApi()..profiles.add(me), prefs: {'rashi': 4}, overrides: [
      solarWebFactoryProvider.overrideWithValue((callbacks) => FakeSolarWeb(callbacks)),
    ]);
    final card = find.byKey(const ValueKey('solar-home'));
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('solar-page')), findsOneWidget);
    expect(analyticsLog.events, contains('solar_open {source: today}'));
  });

  testWidgets('Hindi and a missing moon sign reach the page, and premium unlocks it', (tester) async {
    final api = FakeApi();
    final base = api.skyResult;
    api.skyResult = SkyEvents(moonSign: null, events: base.events);
    final web = await openSolar(tester, api: api, prefs: {'rashi': 4, 'lang': 'hi'});
    expect(web.configs.last, const SolarConfig(language: 'hi', moonSign: null, premium: true));
    expect(find.byKey(const ValueKey('solar-back')), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
  });

  testWidgets('a premium purchase pushes the new config to the page', (tester) async {
    final api = FakeApi()..sub = const Subscription(premium: false);
    final web = await openSolar(tester, api: api);
    expect(web.configs.last.premium, isFalse);

    api.sub = const Subscription(premium: true, plan: 'monthly', provider: 'fake');
    final container = ProviderScope.containerOf(tester.element(find.byType(SolarPage)));
    container.invalidate(subscriptionProvider);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(web.configs.last.premium, isTrue);
  });

  testWidgets('the locked date opens Premium with the solar source and records analytics', (tester) async {
    final api = FakeApi()..sub = const Subscription(premium: false);
    final web = await openSolar(tester, api: api);
    web.send('{"type":"ready"}');
    await tester.pump();
    web.send('{"type":"premium","control":"date"}');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(analyticsLog.events, contains('solar_locked_tap {control: date}'));
    expect(analyticsLog.events, contains('lock_tap {feature: solar}'));
    expect(analyticsLog.events, contains('paywall_view {source: solar}'));
    expect(find.byType(OfferPaywallPage), findsOneWidget);
    expect(tester.widget<OfferPaywallPage>(find.byType(OfferPaywallPage)).source, 'solar');
  });

  testWidgets('Ask Dhruv closes the page and opens the planet topic with the body and date', (tester) async {
    final api = FakeApi();
    final web = await openSolar(tester, api: api);
    web.send('{"type":"ready"}');
    await tester.pump();
    web.send('{"type":"ask","body":"Venus","date":"2026-12-25"}');
    await tester.pumpAndSettle();
    expect(find.byType(SolarPage), findsNothing);
    expect(find.byType(AskScreen), findsOneWidget);
    expect(find.text('About: Venus, 25 Dec'), findsOneWidget);
    final topic = await sendTopicStarter(tester, api);
    expect(topic.source, 'planet');
    expect(topic.label, 'Venus, 25 Dec');
    expect(topic.note, contains('Venus'));
  });

  testWidgets('a failed 3D view shows the friendly error and retries', (tester) async {
    final web = await openSolar(tester);
    web.send('{"type":"ready"}');
    await tester.pump();
    web.fail();
    await tester.pump();
    expect(find.byKey(const ValueKey('solar-failed')), findsOneWidget);
    expect(find.text('The solar system view could not start. Please try again.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('solar-retry')));
    await tester.pump();
    expect(web.reloads, 1);
    expect(find.byKey(const ValueKey('solar-loading')), findsOneWidget);
  });

  testWidgets('going to the background pauses the page and returning resumes it', (tester) async {
    final web = await openSolar(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(web.pauses, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(web.resumes, 1);
  });

  testWidgets('full screen has a floating back button and Android back closes sheets before leaving the page', (tester) async {
    final api = FakeApi()..sub = const Subscription(premium: false);
    final web = await openSolar(tester, api: api);
    web.send('{"type":"ready"}');
    await tester.pump();
    expect(find.byType(AppBar), findsNothing);
    expect(find.byKey(const ValueKey('solar-back')), findsOneWidget);
    web.backResult = true;
    await tester.tap(find.byKey(const ValueKey('solar-back')));
    await tester.pump();
    expect(find.byType(SolarPage), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(SolarPage), findsOneWidget);
    web.backResult = false;
    await tester.tap(find.byKey(const ValueKey('solar-back')));
    await tester.pumpAndSettle();
    expect(find.byType(SolarPage), findsNothing);
  });

  testWidgets('layer and where taps are recorded without coordinates', (tester) async {
    final web = await openSolar(tester);
    web.send('{"type":"ready"}');
    await tester.pump();
    web.send('{"type":"layer","layer":"stars","on":false}');
    web.send('{"type":"where_tap"}');
    await tester.pump();
    expect(analyticsLog.events, contains('solar_layer_change {layer: stars, on: 0}'));
    expect(analyticsLog.events, contains('solar_where_tap'));
  });

  testWidgets('Where to look asks for coarse location only when tapped and sends it to the on-phone page', (tester) async {
    final locator = FakeSkyLocator(const SolarLocation(name: '', latitude: 18.52, longitude: 73.86));
    final web = await openSolar(tester, overrides: [skyLocatorProvider.overrideWithValue(locator)]);
    web.send('{"type":"ready"}');
    await tester.pump();
    expect(locator.calls, 0);
    web.send('{"type":"where_tap"}');
    web.send('{"type":"where"}');
    await tester.pumpAndSettle();
    expect(locator.calls, 1);
    expect(web.locations.single?.latitude, 18.52);
    expect(web.locations.single?.longitude, 73.86);
    expect(analyticsLog.events, contains('solar_location_allowed'));
    // Analytics must never carry coordinates.
    expect(analyticsLog.events.any((e) => e.contains('18.52') || e.contains('73.86')), isFalse);
  });

  testWidgets('when location is refused, Where to look falls back to the app city search', (tester) async {
    final locator = FakeSkyLocator(null);
    final web = await openSolar(tester, overrides: [skyLocatorProvider.overrideWithValue(locator)]);
    web.send('{"type":"ready"}');
    await tester.pump();
    web.send('{"type":"where"}');
    await tester.pumpAndSettle();
    expect(locator.calls, 1);
    expect(find.text('Choose a city for your sky'), findsOneWidget);
    expect(analyticsLog.events, contains('solar_location_denied'));
    await tester.enterText(find.byKey(const ValueKey('city-search')), 'pun');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('city-1259229')));
    await tester.pumpAndSettle();
    expect(web.locations.last?.name, 'Pune, Maharashtra');
    expect(web.locations.last?.latitude, 18.51957);
    expect(analyticsLog.events.where((e) => e == 'solar_location_allowed'), hasLength(1));
    expect(analyticsLog.events.any((e) => e.contains('18.51957')), isFalse);
  });

  testWidgets('a star Ask Dhruv message opens the existing planet topic shape with the star label and note', (tester) async {
    final api = FakeApi();
    final web = await openSolar(tester, api: api);
    web.send('{"type":"ready"}');
    await tester.pump();
    web.send('{"type":"ask","body":"vega","date":"2026-12-25","label":"Abhijit (Vega)","note":"A bright blue-white star in Lyra."}');
    await tester.pumpAndSettle();
    expect(find.byType(SolarPage), findsNothing);
    expect(find.text('About: Abhijit (Vega), 25 Dec'), findsOneWidget);
    final topic = await sendTopicStarter(tester, api);
    expect(topic.source, 'planet');
    expect(topic.label, 'Abhijit (Vega), 25 Dec');
    expect(topic.note, 'A bright blue-white star in Lyra.');
  });

  test('computeSkyOrientation calculates azimuth, altitude, and magnetic accuracy flag', () {
    // Upright portrait phone facing North: +Y is Up, -Z is North (magnetic field has -Z horizontal and -Y downward dip).
    final north = computeSkyOrientation(ax: 0, ay: 9.81, az: 0, mx: 0, my: -30, mz: -30)!;
    expect(north.available, isTrue);
    expect(north.azimuth, closeTo(0, 0.5));
    expect(north.altitude, closeTo(0, 0.5));
    expect(north.lowAccuracy, isFalse);

    // Facing East: -Z points East, +X points South, so North is -X.
    final east = computeSkyOrientation(ax: 0, ay: 9.81, az: 0, mx: -30, my: -30, mz: 0)!;
    expect(east.azimuth, closeTo(90, 0.5));
    expect(east.altitude, closeTo(0, 0.5));

    // Tilted up 45 deg facing North: world Up is (0, cos 45, -sin 45) in device frame.
    final up45 = computeSkyOrientation(ax: 0, ay: 6.94, az: -6.94, mx: 0, my: 0, mz: -40)!;
    expect(up45.azimuth, closeTo(0, 1));
    expect(up45.altitude, closeTo(45, 0.5));

    // Magnetic interference outside 18..75 uT flags lowAccuracy.
    final noisy = computeSkyOrientation(ax: 0, ay: 9.81, az: 0, mx: 0, my: -30, mz: -95)!;
    expect(noisy.lowAccuracy, isTrue);

    // Degenerate free-fall / zero magnetic field returns null safely.
    expect(computeSkyOrientation(ax: 0, ay: 0, az: 0, mx: 0, my: 0, mz: -30), isNull);
    expect(computeSkyOrientation(ax: 0, ay: 9.81, az: 0, mx: 0, my: 0, mz: 0), isNull);
  });

  testWidgets('sky sensor starts only when needed, stops on background/exit, and forwards readings', (tester) async {
    final sensor = FakeSkySensor();
    final web = await openSolar(tester, overrides: [skySensorProvider.overrideWithValue(sensor)]);
    web.send('{"type":"ready"}');
    await tester.pump();
    expect(sensor.listens, 0);

    // WebView requests fallback native sensor when deviceorientationabsolute is absent.
    web.send('{"type":"need_sensor","active":true}');
    await tester.pump();
    expect(sensor.listens, 1);

    sensor.controller!.add(const SkyOrientation(available: true, azimuth: 120, altitude: 35, lowAccuracy: false));
    await tester.pump();
    expect(web.sensors, hasLength(1));
    expect(web.sensors.single.azimuth, 120);
    expect(web.sensors.single.altitude, 35);

    // App background stops the sensor; resuming restarts it while live sky is active.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(sensor.cancels, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(sensor.listens, 2);

    // Leaving live sky stops the sensor, and haptic feedback messages are handled.
    web.send('{"type":"haptic"}');
    web.send('{"type":"need_sensor","active":false}');
    await tester.pump();
    expect(sensor.cancels, 2);

    // Background/resume outside live sky does NOT restart sensors.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(sensor.listens, 2);
  });

  testWidgets('pick_city updates city without clearing existing location on cancel', (tester) async {
    final locator = FakeSkyLocator(const SolarLocation(name: '', latitude: 28.61, longitude: 77.21));
    final web = await openSolar(tester, overrides: [skyLocatorProvider.overrideWithValue(locator)]);
    web.send('{"type":"ready"}');
    await tester.pump();
    web.send('{"type":"where"}');
    await tester.pumpAndSettle();
    expect(web.locations, hasLength(1));

    // Dismissing city picker keeps existing location intact.
    web.send('{"type":"pick_city"}');
    await tester.pumpAndSettle();
    expect(find.text('Choose a city for your sky'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(web.locations, hasLength(1));

    // Picking a city sends the new location.
    web.send('{"type":"pick_city"}');
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('city-search')), 'pun');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('city-1259229')));
    await tester.pumpAndSettle();
    expect(web.locations.last?.name, 'Pune, Maharashtra');
  });

  testWidgets('opening the city sheet pauses rendering and sensor, and closing resumes while respecting app background', (tester) async {
    final sensor = FakeSkySensor();
    final web = await openSolar(tester, overrides: [skySensorProvider.overrideWithValue(sensor)]);
    web.send('{"type":"ready"}');
    web.send('{"type":"need_sensor","active":true}');
    await tester.pump();
    expect(sensor.listens, 1);
    expect(web.pauses, 0);
    expect(web.resumes, 0);

    // Opening the city sheet pauses web rendering and stops the sensor stream.
    web.send('{"type":"pick_city"}');
    await tester.pumpAndSettle();
    expect(find.text('Choose a city for your sky'), findsOneWidget);
    expect(web.pauses, 1);
    expect(sensor.cancels, 1);

    // Closing the city sheet resumes web rendering and restarts the sensor stream.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(web.resumes, 1);
    expect(sensor.listens, 2);

    // If app goes to background while the city sheet is open, closing the sheet stays paused until app resumes.
    web.send('{"type":"pick_city"}');
    await tester.pumpAndSettle();
    expect(web.pauses, 2);
    expect(sensor.cancels, 2);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(web.pauses, 2);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(web.resumes, 1);
    expect(sensor.listens, 2);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(web.resumes, 2);
    expect(sensor.listens, 3);
  });
}
