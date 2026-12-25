import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/api/sky.dart';
import 'package:astrodaily/core/i18n/strings.dart';
import 'package:astrodaily/core/state/billing.dart';
import 'package:astrodaily/features/ask/ask_screen.dart';
import 'package:astrodaily/features/premium/paywall_page.dart';
import 'package:astrodaily/features/sky/solar_model.dart';
import 'package:astrodaily/features/sky/solar_page.dart';
import 'package:astrodaily/features/sky/solar_web.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

  @override
  Widget build(BuildContext context) => const SizedBox(key: ValueKey('solar-fake-web'));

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

Future<FakeSolarWeb> openSolar(
  WidgetTester tester, {
  FakeApi? api,
  Map<String, Object> prefs = const {'rashi': 4},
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
    expect(find.descendant(of: find.byType(SolarPage), matching: find.text('सौर मंडल')), findsOneWidget);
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

  testWidgets('a locked control opens Premium with the solar source and records analytics', (tester) async {
    final api = FakeApi()..sub = const Subscription(premium: false);
    final web = await openSolar(tester, api: api);
    web.send('{"type":"ready"}');
    await tester.pump();
    web.send('{"type":"premium","control":"slider"}');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(analyticsLog.events, contains('solar_locked_tap {control: slider}'));
    expect(analyticsLog.events, contains('lock_tap {feature: solar}'));
    expect(analyticsLog.events, contains('paywall_view {source: solar}'));
    expect(find.byType(PaywallPage), findsOneWidget);
    expect(tester.widget<PaywallPage>(find.byType(PaywallPage)).source, 'solar');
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
}
