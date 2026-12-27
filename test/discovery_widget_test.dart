import 'dart:math';

import 'package:astrodaily/core/api/fasts.dart';
import 'package:astrodaily/core/api/inbox.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/discovery/discovery_rules.dart';
import 'package:astrodaily/core/discovery/discovery_service.dart';
import 'package:astrodaily/core/push/push_service.dart';
import 'package:astrodaily/core/state/billing.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:astrodaily/features/auth/birth_details_page.dart';
import 'package:astrodaily/features/auth/setup_screen.dart' show BirthTimePage;
import 'package:astrodaily/features/calendar/date_check_page.dart';
import 'package:astrodaily/features/calendar/fasts_page.dart';
import 'package:astrodaily/features/calendar/muhurta_page.dart';
import 'package:astrodaily/features/calendar/week_page.dart';
import 'package:astrodaily/features/chart/match_page.dart';
import 'package:astrodaily/features/chart/yogas_page.dart';
import 'package:astrodaily/features/sky/sky_sensor.dart';
import 'package:astrodaily/features/sky/solar_model.dart';
import 'package:astrodaily/features/sky/solar_page.dart';
import 'package:astrodaily/features/sky/solar_web.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

class _StubSolarWeb implements SolarWebController {
  @override
  Widget build(BuildContext context) => const SizedBox(key: ValueKey('solar-web'));
  @override
  Future<void> configure(SolarConfig config) async {}
  @override
  Future<void> setLocation(SolarLocation? location) async {}
  @override
  Future<void> setSensor(SkyOrientation orientation) async {}
  @override
  Future<bool> handleBack() async => false;
  @override
  Future<void> pause() async {}
  @override
  Future<void> resume() async {}
  @override
  Future<void> reload() async {}
  @override
  void dispose() {}
}

void main() {
  testWidgets('Coming up for you sits between AreaTiles and SolarHomeCard on Today only, with fast date and explore source', (tester) async {
    final now = DateTime.now();
    final fastDate = DateTime(now.year, now.month, now.day + 1);
    final api = FakeApi()
      ..upcomingFastDays = [
        FastDay(
          kind: 'ekadashi',
          date: fastDate,
          name: const Named('Putrada Ekadashi', 'पुत्रदा एकादशी'),
          paksha: 'shukla',
        ),
      ];

    await pumpApp(
      tester,
      prefs: {'rashi': 4},
      api: api,
      overrides: [discoveryRandomProvider.overrideWithValue(Random(1))],
    );

    expect(find.byKey(const ValueKey('explore-section')), findsOneWidget);
    expect(find.text('Coming up for you'), findsOneWidget);
    expect(find.text('Putrada Ekadashi'), findsOneWidget);

    final areaY = tester.getTopLeft(find.byKey(const ValueKey('area-tile-mind'))).dy;
    final exploreY = tester.getTopLeft(find.byKey(const ValueKey('explore-section'))).dy;
    final solarY = tester.getTopLeft(find.byKey(const ValueKey('solar-home'))).dy;
    expect(exploreY, greaterThan(areaY));
    expect(solarY, greaterThan(exploreY));

    // Tomorrow hides ExploreGrid.
    await tester.tap(find.byKey(const ValueKey('day-tile-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('explore-section')), findsNothing);

    // Back to Today and tap Good timings -> MuhurtaPage + source: explore.
    await tester.tap(find.byKey(const ValueKey('day-tile-0')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('explore-tile-muhurta')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('explore-tile-muhurta')));
    await tester.pumpAndSettle();
    expect(find.byType(MuhurtaPage), findsOneWidget);
    expect(analyticsLog.events, contains('feature_open {feature: muhurta, source: explore}'));

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Coming up for you falls back cleanly when fasts fail', (tester) async {
    final api = FakeApi()..fastsFail = true;
    await pumpApp(tester, prefs: {'rashi': 4}, api: api);
    expect(find.byKey(const ValueKey('explore-tile-fasts')), findsOneWidget);
    expect(find.text('Next fast'), findsOneWidget);
    expect(find.text('Ekadashi & fasts'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Explore match route redirects cleanly when no birth profile exists', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4}, api: FakeApi());
    await tester.ensureVisible(find.byKey(const ValueKey('explore-tile-match')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('explore-tile-match')));
    await tester.pumpAndSettle();
    expect(find.byType(BirthDetailsPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Explore yogas route redirects cleanly when birth time is missing', (tester) async {
    final apiNoTime = FakeApi()
      ..profiles.add(const BirthProfile(
        id: 'p1',
        label: 'Me',
        birthDate: '1990-01-02',
        birthTime: null,
        placeName: 'Pune',
        moonSign: 4,
      ));
    await pumpApp(tester, api: apiNoTime);
    await tester.ensureVisible(find.byKey(const ValueKey('explore-tile-yogas')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('explore-tile-yogas')));
    await tester.pumpAndSettle();
    expect(find.byType(BirthTimePage), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Explore tiles open fasts, week, date_check, match, and yogas with source explore when profile ready', (tester) async {
    final apiFull = FakeApi()
      ..profiles.add(const BirthProfile(
        id: 'p1',
        label: 'Me',
        birthDate: '1990-01-02',
        birthTime: '07:45',
        placeName: 'Pune',
        moonSign: 4,
      ));
    await pumpApp(tester, api: apiFull);
    for (final (key, type, feature) in [
      ('explore-tile-fasts', FastsPage, 'fasts'),
      ('explore-tile-week', WeekPage, 'week'),
      ('explore-tile-date_check', DateCheckPage, 'date_check'),
      ('explore-tile-match', MatchPage, 'match'),
      ('explore-tile-yogas', YogasPage, 'yogas'),
    ]) {
      await tester.ensureVisible(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
      expect(find.byType(type), findsOneWidget, reason: key);
      expect(analyticsLog.events, contains('feature_open {feature: $feature, source: explore}'));
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Dhruv bubble shows Premium note before tap and Dismiss logs dhruv_bubble_dismissed', (tester) async {
    await pumpApp(
      tester,
      prefs: {
        'rashi': 4,
        'discovery_v1': '{"features":{"solar":{"opened_ms":9999999999999,"opened_day":"2099-01-01"},"match":{"opened_ms":9999999999999,"opened_day":"2099-01-01"},"week":{"opened_ms":9999999999999,"opened_day":"2099-01-01"}}}',
      },
      api: FakeApi(),
      overrides: [
        isPremiumProvider.overrideWith((ref) => false),
        discoveryRandomProvider.overrideWithValue(Random(0)),
      ],
    );

    expect(find.byKey(const ValueKey('dhruv-bubble-muhurta')), findsNothing);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('dhruv-bubble-muhurta')), findsOneWidget);
    expect(find.byKey(const ValueKey('bubble-premium-note')), findsOneWidget);
    expect(analyticsLog.events, contains('dhruv_bubble_shown {feature: muhurta, group: 2}'));

    await tester.tap(find.byKey(const ValueKey('bubble-not-now')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('dhruv-bubble-muhurta')), findsNothing);
    expect(analyticsLog.events, contains('dhruv_bubble_dismissed {feature: muhurta, group: 2}'));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Dhruv bubble Show me opens SolarPage with source bubble', (tester) async {
    await pumpApp(
      tester,
      prefs: {
        'rashi': 4,
        'discovery_v1': '{"features":{"match":{"opened_ms":9999999999999,"opened_day":"2099-01-01"},"week":{"opened_ms":9999999999999,"opened_day":"2099-01-01"},"muhurta":{"opened_ms":9999999999999,"opened_day":"2099-01-01"}}}',
      },
      api: FakeApi(),
      overrides: [
        discoveryRandomProvider.overrideWithValue(Random(0)),
        solarWebFactoryProvider.overrideWithValue((_) => _StubSolarWeb()),
      ],
    );

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('dhruv-bubble-solar')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('bubble-show-me')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(SolarPage), findsOneWidget);
    expect(analyticsLog.events, contains('feature_open {feature: solar, source: bubble}'));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Dhruv bubble does not appear on Sounds or Chat tabs or behind a pushed screen', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4});
    // Switch to Sounds tab before 3s timer fires.
    await tester.tap(find.byKey(const ValueKey('tab-3')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 4));
    expect(find.byKey(const ValueKey('bubble-show-me')), findsNothing);

    // Switch back to Today, push a page before 3s timer fires -> bubble suppressed over pushed route.
    await tester.tap(find.byKey(const ValueKey('tab-0')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('explore-tile-week')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('explore-tile-week')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 4));
    expect(find.byKey(const ValueKey('bubble-show-me')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('discovery notification schedules without permission prompt and handles notification tap with source notification', (tester) async {
    final push = FakePush(allowed: true);
    await pumpApp(
      tester,
      prefs: {'rashi': 4, 'push_prompted': true},
      api: FakeApi(),
      overrides: [
        pushServiceProvider.overrideWithValue(push),
        discoveryRandomProvider.overrideWithValue(Random(2)),
      ],
    );

    expect(push.asked, 0);
    final planned = reminderLog.scheduled.where((e) => e.id == discoveryNotificationId).toList();
    expect(planned, hasLength(1));
    expect(planned.first.requestPermission, isFalse);
    expect(planned.first.at.hour, DiscoveryRules.notificationHour);
    expect(planned.first.payload, startsWith(discoveryPayloadPrefix));

    reminderLog.tapPayload('${discoveryPayloadPrefix}date_check');
    await tester.pumpAndSettle();
    expect(find.byType(DateCheckPage), findsOneWidget);
    expect(analyticsLog.events, contains('feature_open {feature: date_check, source: notification}'));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('discovery notification cold-start initialPayload opens target screen with source notification', (tester) async {
    final push = FakePush(allowed: true);
    final customReminders = FakeReminders()..initialPayload = '${discoveryPayloadPrefix}date_check';
    await pumpApp(
      tester,
      prefs: {'rashi': 4, 'push_prompted': true},
      api: FakeApi(),
      reminders: customReminders,
      overrides: [
        pushServiceProvider.overrideWithValue(push),
      ],
    );

    await tester.pumpAndSettle();
    expect(find.byType(DateCheckPage), findsOneWidget);
    expect(analyticsLog.events, contains('feature_open {feature: date_check, source: notification}'));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('server extra push in inbox on today cancels/defers same-day discovery notification, and extraTips off cancels', (tester) async {
    final now = DateTime.now();
    final push = FakePush(allowed: true);
    final api = FakeApi()
      ..inboxItems = [
        InboxItem(
          id: 1,
          title: 'Ekadashi today',
          body: 'Tap to see fasts',
          action: 'fasts',
          at: DateTime(now.year, now.month, now.day, 8, 30),
          read: false,
        ),
      ];

    await pumpApp(
      tester,
      prefs: {'rashi': 4, 'push_prompted': true},
      api: api,
      overrides: [pushServiceProvider.overrideWithValue(push)],
    );

    final planned = reminderLog.scheduled.where((e) => e.id == discoveryNotificationId).toList();
    expect(planned, hasLength(1));
    final scheduledDay = DateTime(planned.first.at.year, planned.first.at.month, planned.first.at.day);
    final today = DateTime(now.year, now.month, now.day);
    expect(scheduledDay.isAfter(today), isTrue);

    await tester.tap(find.byKey(const ValueKey('tab-4')));
    await tester.pumpAndSettle();
    await tapKey(tester, const ValueKey('me-extra-tips'));
    expect(reminderLog.scheduled.where((e) => e.id == discoveryNotificationId), isEmpty);
    expect(reminderLog.cancelled, contains(discoveryNotificationId));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('daily reminder in inbox does not defer discovery notification across days', (tester) async {
    final now = DateTime.now();
    final push = FakePush(allowed: true);
    final api = FakeApi()
      ..inboxItems = [
        InboxItem(
          id: 1,
          title: 'Sun shapes your career today',
          body: 'Tap to read',
          action: 'planet:career',
          at: DateTime(now.year, now.month, now.day, 7, 30),
          read: false,
        ),
        InboxItem(
          id: 2,
          title: 'Dhruv message',
          body: 'Check in',
          action: 'dhruv',
          at: DateTime(now.year, now.month, now.day, 8, 0),
          read: false,
        ),
      ];

    await pumpApp(
      tester,
      prefs: {'rashi': 4, 'push_prompted': true},
      api: api,
      overrides: [pushServiceProvider.overrideWithValue(push)],
    );

    final planned = reminderLog.scheduled.where((e) => e.id == discoveryNotificationId).toList();
    expect(planned, hasLength(1));
    final scheduledDay = DateTime(planned.first.at.year, planned.first.at.month, planned.first.at.day);
    final today = DateTime(now.year, now.month, now.day);
    // Notice FakeApp clock starts at 06:00 AM, so 14:00 today is still ahead and NOT deferred to tomorrow!
    expect(scheduledDay, today);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('inbox listener skips non-qualifying items and still catches a later extra push dated today', (tester) async {
    final now = DateTime.now();
    final push = FakePush(allowed: true);
    final api = FakeApi()
      ..inboxItems = [
        InboxItem(
          id: 1,
          title: 'Sun shapes your career today',
          body: 'Daily morning reminder',
          action: 'planet:career',
          at: DateTime(now.year, now.month, now.day, 7, 30),
          read: false,
        ),
        InboxItem(
          id: 2,
          title: 'Dhruv check-in',
          body: 'Message',
          action: 'dhruv',
          at: DateTime(now.year, now.month, now.day, 8, 0),
          read: false,
        ),
        InboxItem(
          id: 3,
          title: 'Ekadashi today',
          body: 'Tap to see fasts',
          action: 'fasts',
          at: DateTime(now.year, now.month, now.day, 8, 30),
          read: false,
        ),
      ];

    await pumpApp(
      tester,
      prefs: {'rashi': 4, 'push_prompted': true},
      api: api,
      overrides: [pushServiceProvider.overrideWithValue(push)],
    );

    final planned = reminderLog.scheduled.where((e) => e.id == discoveryNotificationId).toList();
    expect(planned, hasLength(1));
    final scheduledDay = DateTime(planned.first.at.year, planned.first.at.month, planned.first.at.day);
    final today = DateTime(now.year, now.month, now.day);
    expect(scheduledDay.isAfter(today), isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('push tap and foreground daily planet:* or dhruv pushes do not defer today notification, while extra push does', (tester) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final push = FakePush(allowed: true);
    final api = FakeApi();

    await pumpApp(
      tester,
      prefs: {'rashi': 4, 'push_prompted': true},
      api: api,
      overrides: [pushServiceProvider.overrideWithValue(push)],
    );

    // Daily reminder foreground & tap -> stays on today!
    push.arrived.add(const ForegroundPush(title: 'Morning', body: 'Planets', action: 'planet:mind'));
    await tester.pumpAndSettle();
    var planned = reminderLog.scheduled.where((e) => e.id == discoveryNotificationId).toList();
    expect(DateTime(planned.last.at.year, planned.last.at.month, planned.last.at.day), today);

    push.tap('dhruv');
    await tester.pumpAndSettle();
    planned = reminderLog.scheduled.where((e) => e.id == discoveryNotificationId).toList();
    expect(DateTime(planned.last.at.year, planned.last.at.month, planned.last.at.day), today);

    // Genuine extra push in foreground -> defers off today!
    push.arrived.add(const ForegroundPush(title: 'Sunday', body: 'Week ahead', action: 'week'));
    await tester.pumpAndSettle();
    planned = reminderLog.scheduled.where((e) => e.id == discoveryNotificationId).toList();
    expect(DateTime(planned.last.at.year, planned.last.at.month, planned.last.at.day).isAfter(today), isTrue);
    await tester.pumpWidget(const SizedBox());
  });
}
