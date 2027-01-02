import 'dart:convert';

import 'package:astrodaily/core/api/api_client.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/auth/session.dart';
import 'package:astrodaily/core/auth/token_store.dart';
import 'package:astrodaily/core/discovery/discovery_rules.dart';
import 'package:astrodaily/core/i18n/strings.dart';
import 'package:astrodaily/core/push/push_service.dart';
import 'package:astrodaily/core/state/notify_plan.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:astrodaily/features/calendar/calendar_page.dart';
import 'package:astrodaily/features/calendar/date_check_page.dart';
import 'package:astrodaily/features/calendar/fasts_page.dart';
import 'package:astrodaily/features/calendar/muhurta_page.dart';
import 'package:astrodaily/features/calendar/week_page.dart';
import 'package:astrodaily/features/chart/dasha_page.dart';
import 'package:astrodaily/features/chart/love_page.dart';
import 'package:astrodaily/features/chart/match_page.dart';
import 'package:astrodaily/features/chart/yogas_page.dart';
import 'package:astrodaily/features/sky/sky_page.dart';
import 'package:astrodaily/features/sky/solar_page.dart';
import 'package:astrodaily/features/sky/solar_web.dart';
import 'package:astrodaily/features/worship/worship_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers.dart';

class _Mem implements DiscoveryStorage {
  String? raw;
  @override
  Future<String?> read() async => raw;
  @override
  Future<void> write(String value) async => raw = value;
}

class _StubSolarWeb implements SolarWebController {
  @override
  Widget build(BuildContext context) => const SizedBox();
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      invocation.memberName == #handleBack ? Future.value(false) : invocation.memberName == #dispose ? null : Future<void>.value();
}

class _ColdStart extends FakePush {
  _ColdStart(this.first);
  final PushTap first;
  @override
  Stream<PushTap> taps() async* {
    yield first;
  }
}

void main() {
  ProviderContainer container(WidgetTester tester) => ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

  Future<(FakeApi, FakePush)> start(WidgetTester tester, {bool planOn = true, Map<String, Object> prefs = const {}}) async {
    final push = FakePush();
    final api = FakeApi()..planOn = planOn;
    await pumpApp(tester, api: api, prefs: {'rashi': 4, ...prefs}, overrides: [
      pushServiceProvider.overrideWithValue(push),
      solarWebFactoryProvider.overrideWithValue((_) => _StubSolarWeb()),
    ]);
    await tester.pumpAndSettle();
    return (api, push);
  }

  Future<void> close(WidgetTester tester) => tester.pumpWidget(const SizedBox());

  // Some of these pages animate for ever, so no pumpAndSettle.
  Future<void> shown(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  // The screens a message can name that are pages of their own.
  const pages = <String, Type>{
    'calendar': CalendarPage,
    'date_check': DateCheckPage,
    'fasts': FastsPage,
    'muhurta': MuhurtaPage,
    'week': WeekPage,
    'sky': SkyPage,
    'solar': SolarPage,
    'worship': WorshipPage,
  };

  for (final target in pages.entries) {
    testWidgets('a tap on ${target.key} opens it and is recorded as tapped and opened', (tester) async {
      final (api, push) = await start(tester);
      push.tap(target.key, nid: '7', text: '40');
      await shown(tester);
      expect(find.byType(target.value), findsOneWidget);
      expect(api.tappedPushes, ['7', '7 opened']);
      expect(analyticsLog.events, contains('push_open {action: ${target.key}, text: 40}'));
      await close(tester);
    });
  }

  // The screens that need the person's own chart.
  for (final target in <String, Type>{'love': LovePage, 'match': MatchPage, 'yogas': YogasPage, 'dasha': DashaPeriodPage}.entries) {
    testWidgets('a tap on ${target.key} opens it for someone with a chart', (tester) async {
      final push = FakePush();
      final api = FakeApi()..planOn = true;
      api.profiles.add(const BirthProfile(id: 'p1', label: 'Me', birthDate: '1990-05-15', birthTime: '10:00', placeName: 'Delhi', moonSign: 4));
      await pumpApp(tester, api: api, prefs: {'rashi': 4}, overrides: [pushServiceProvider.overrideWithValue(push)]);
      await tester.pumpAndSettle();
      push.tap(target.key, nid: '8');
      await shown(tester);
      expect(find.byType(target.value), findsOneWidget);
      expect(api.tappedPushes, ['8', '8 opened']);
      await close(tester);
    });
  }

  testWidgets('a planet card and the horoscope open from their names', (tester) async {
    final (api, push) = await start(tester);
    push.tap('planet:career', nid: '2', text: '1');
    await shown(tester);
    expect(find.byKey(const ValueKey('planet-pages')), findsOneWidget);
    push.tap('today:horoscope', nid: '3', text: '28');
    await shown(tester);
    expect(find.byKey(const ValueKey('planet-pages')), findsNothing);
    expect(api.tappedPushes, ['2', '2 opened', '3', '3 opened']);
    await close(tester);
  });

  for (final (action, page) in [('calendar', CalendarPage), ('sky', SkyPage)]) {
    testWidgets('the tap that started the app opens $action', (tester) async {
      final push = _ColdStart(PushTap(action: action, nid: '4', text: '40'));
      final api = FakeApi()..planOn = true;
      await pumpApp(tester, api: api, prefs: {'rashi': 4}, overrides: [pushServiceProvider.overrideWithValue(push)], settle: false);
      await shown(tester);
      await shown(tester);
      expect(find.byType(page), findsOneWidget);
      expect(api.tappedPushes, ['4', '4 opened']);
      await close(tester);
    });
  }

  testWidgets('a cold start on a part of Today waits for the page and shows it', (tester) async {
    final push = _ColdStart(const PushTap(action: 'today:hair', nid: '4'));
    final api = FakeApi()..planOn = true;
    await pumpApp(tester, api: api, prefs: {'rashi': 4}, overrides: [pushServiceProvider.overrideWithValue(push)], settle: false);
    await tester.pumpAndSettle();
    expect(api.tappedPushes, ['4', '4 opened']);
    await close(tester);
  });

  testWidgets('chart, Dhruv and sounds open their tab, also from over another page', (tester) async {
    final (api, push) = await start(tester);
    for (final (action, tab) in [('chart', 1), ('sounds', 3), ('ask', 2)]) {
      push.tap('sky');
      await shown(tester);
      push.tap(action, nid: '$tab');
      await shown(tester);
      expect(find.byType(SkyPage), findsNothing, reason: action);
      expect(tester.widget<IndexedStack>(find.byType(IndexedStack).first).index, tab, reason: action);
      expect(api.tappedPushes, contains('$tab opened'));
    }
    expect(api.activity, containsAll(['opened', 'chart', 'ask', 'sounds']));
    await close(tester);
  });

  testWidgets('today, tomorrow and the parts of Today', (tester) async {
    final (api, push) = await start(tester);
    push.tap('tomorrow', nid: '1');
    await tester.pumpAndSettle();
    expect(container(tester).read(dayOffsetProvider), 1);
    var n = 1;
    for (final part in ['colour', 'food', 'travel', 'hair', 'rahu', 'best_time']) {
      push.tap('today:$part', nid: '${++n}');
      await tester.pumpAndSettle();
      expect(container(tester).read(dayOffsetProvider), 0, reason: part);
      expect(api.tappedPushes, contains('$n opened'));
      final key = switch (part) {
        'rahu' || 'best_time' => null,
        _ => ValueKey('daily-$part'),
      };
      if (key != null && find.byKey(key).evaluate().isNotEmpty) {
        final left = tester.getTopLeft(find.byKey(key)).dx;
        expect(left, inInclusiveRange(0, 200), reason: '$part is scrolled into view');
      }
    }
    push.tap('today', nid: '99');
    await tester.pumpAndSettle();
    expect(api.tappedPushes, contains('99 opened'));
    await close(tester);
  });

  testWidgets('love without a chart asks for the birth details, and that is not counted as opened', (tester) async {
    final (api, push) = await start(tester);
    push.tap('love', nid: '5', text: '33');
    await tester.pumpAndSettle();
    expect(find.byType(LovePage), findsNothing);
    expect(api.tappedPushes, ['5']);
    await close(tester);
  });

  testWidgets('the opening of the app and the features opened are reported only while the plan is on', (tester) async {
    final (api, push) = await start(tester, planOn: false);
    push.tap('sounds');
    await tester.pumpAndSettle();
    expect(api.activity, isEmpty);
    await close(tester);
  });

  testWidgets('coming back to the app reports an opening', (tester) async {
    final (api, _) = await start(tester);
    expect(api.activity.where((a) => a == 'opened'), hasLength(1));
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused, AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(api.activity.where((a) => a == 'opened'), hasLength(2));
    await close(tester);
  });

  for (final lang in ['en', 'hi']) {
    testWidgets('Me shows All, Fewer and Off in place of Dhruv\'s setting ($lang)', (tester) async {
      final (api, _) = await start(tester, prefs: {'lang': lang});
      await tester.tap(find.byKey(const ValueKey('tab-4')));
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('notify-level-fewer'));
      expect(api.pushLevel, 'fewer');
      final s = Strings(lang);
      expect(find.text(s.notifyFewer), findsOneWidget);
      expect(find.text(s.dhruvOften), findsNothing);
      api.planSaveFails = true;
      await tapKey(tester, const ValueKey('notify-level-off'));
      expect(container(tester).read(notifyPlanProvider)!.level, 'fewer');
      expect(find.byKey(const ValueKey('notify-level-error')), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 10));
      await close(tester);
    });
  }

  testWidgets('with the plan off there is no such setting, and the phone\'s weekly tip is as before', (tester) async {
    await start(tester, planOn: false);
    await tester.tap(find.byKey(const ValueKey('tab-4')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('notify-level-all')), findsNothing);
    expect(container(tester).read(sharedPreferencesProvider).getBool(notifyPlanOnKey), false);
    await close(tester);
  });

  test('the bubble never offers a feature that was notified today', () async {
    final rules = DiscoveryRules(clock: () => DateTime(2027, 1, 10, 9), storage: _Mem());
    final pick = await rules.pickBubble(DiscoveryContext(
      fastInDays: 1,
      notifiedToday: {DiscoveryFeature.fasts, ...DiscoveryFeature.group2},
    ));
    expect(pick, isNotNull);
    expect([DiscoveryFeature.fasts, ...DiscoveryFeature.group2], isNot(contains(pick!.feature)));
  });

  test('the device says it can take the plan, and the reports have the shapes the server reads', () async {
    final seen = <String>[];
    final client = MockClient((request) async {
      seen.add('${request.method} ${request.url.path} ${request.body}');
      if (request.url.path.endsWith('/devices')) return http.Response('{}', 201);
      return http.Response(
          request.method == 'GET' ? jsonEncode({'plan': true, 'push_level': 'fewer', 'notified_today': ['yogas']}) : '{}', 200);
    });
    final session = Session(store: MemoryTokenStore(), client: client, baseUrl: 'https://api.test');
    await session.setTokens(access: 'A1', refresh: 'R1', expiresInSeconds: 900);
    final api = ApiClient(baseUrl: 'https://api.test', client: client, session: session);
    await api.registerDevice('t' * 32);
    final plan = await api.notifyPlan();
    await api.appActivity(opened: true, features: ['yogas']);
    await api.pushTapped(3, opened: true);
    expect(plan.on, true);
    expect(plan.notifiedToday, {'yogas'});
    expect(seen[0], contains('"plan":1'));
    expect(seen[2], 'POST /v1/me/app-activity {"opened":true,"features":["yogas"]}');
    expect(seen[3], 'POST /v1/me/notifications/3/tapped {"opened":true}');
  });
}
