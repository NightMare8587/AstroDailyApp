import 'dart:math';

import 'package:astrodaily/core/discovery/discovery_rules.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemStorage implements DiscoveryStorage {
  String? _raw;

  @override
  Future<String?> read() async => _raw;

  @override
  Future<void> write(String value) async => _raw = value;
}

void main() {
  late _MemStorage storage;
  late DateTime now;
  late DiscoveryRules rules;

  setUp(() {
    storage = _MemStorage();
    now = DateTime(2026, 1, 10, 9, 0);
    rules = DiscoveryRules(
      clock: () => now,
      storage: storage,
      random: Random(42),
    );
  });

  test('group priority order: time-bound > group2 > group3 > group4 rediscovery', () async {
    // Group 1 beats never-opened Group 2.
    final g1 = await rules.pickBubble(const DiscoveryContext(
      fastInDays: 1,
      fastName: 'Ekadashi',
      fastDateLabel: '11 January',
    ));
    expect(g1?.feature, DiscoveryFeature.fasts);
    expect(g1?.group, 1);

    // Without time-bound signals, picks from Group 2 first.
    final g2 = await rules.pickBubble(const DiscoveryContext());
    expect(g2?.group, 2);
    expect(DiscoveryFeature.group2, contains(g2?.feature));

    // Mark all Group 2 features opened.
    for (final f in DiscoveryFeature.group2) {
      await rules.markOpened(f);
    }
    now = now.add(const Duration(days: 1));
    final g3 = await rules.pickBubble(const DiscoveryContext());
    expect(g3?.group, 3);
    expect(DiscoveryFeature.group3, contains(g3?.feature));

    // Mark all Group 3 features opened too.
    for (final f in DiscoveryFeature.group3) {
      await rules.markOpened(f);
    }
    now = now.add(const Duration(days: 1));
    // Before 14 days have passed since opening, nothing in Group 4 is eligible.
    expect(await rules.pickBubble(const DiscoveryContext()), isNull);

    // Jump 14 days ahead: Group 4 unlocks.
    now = now.add(const Duration(days: 14));
    final g4 = await rules.pickBubble(const DiscoveryContext());
    expect(g4?.group, 4);
  });

  test('inside a group, never-shown and oldest-shown come before recently-shown', () async {
    // Dismiss or skip showing each Group 2 feature by marking shown on sequential days,
    // except 'match' which stays never shown.
    await rules.markBubbleShown(DiscoveryFeature.solar);
    now = now.add(const Duration(days: 1));
    await rules.markBubbleShown(DiscoveryFeature.week);
    now = now.add(const Duration(days: 1));
    await rules.markBubbleShown(DiscoveryFeature.muhurta);
    now = now.add(const Duration(days: 1));

    final pick1 = await rules.pickBubble(const DiscoveryContext());
    expect(pick1?.feature, DiscoveryFeature.match); // never shown wins

    await rules.markBubbleShown(DiscoveryFeature.match);
    now = now.add(const Duration(days: 1));

    // Now all 4 were shown; solar was shown earliest so it must come next.
    final pick2 = await rules.pickBubble(const DiscoveryContext());
    expect(pick2?.feature, DiscoveryFeature.solar);
  });

  test('limits to 1 bubble per local day', () async {
    final first = await rules.pickBubble(const DiscoveryContext());
    expect(first, isNotNull);
    await rules.markBubbleShown(first!.feature);

    // Same day even hours later: blocked.
    now = now.add(const Duration(hours: 6));
    expect(await rules.pickBubble(const DiscoveryContext()), isNull);

    // Next calendar day: allowed again.
    now = DateTime(now.year, now.month, now.day + 1, 9, 0);
    expect(await rules.pickBubble(const DiscoveryContext()), isNotNull);
  });

  test('dismissed feature waits 14 days, then 60 days after second dismissal', () async {
    // Open everything in Group 2 & 3 except 'solar' so 'solar' is the sole candidate.
    for (final f in [...DiscoveryFeature.group2, ...DiscoveryFeature.group3]) {
      if (f != DiscoveryFeature.solar) await rules.markOpened(f);
    }

    final p1 = await rules.pickBubble(const DiscoveryContext());
    expect(p1?.feature, DiscoveryFeature.solar);
    await rules.markBubbleShown(DiscoveryFeature.solar);
    await rules.markBubbleDismissed(DiscoveryFeature.solar);

    now = now.add(const Duration(days: 13));
    expect(await rules.pickBubble(const DiscoveryContext()), isNull);

    now = now.add(const Duration(days: 1)); // Day 14
    final p2 = await rules.pickBubble(const DiscoveryContext());
    expect(p2?.feature, DiscoveryFeature.solar);
    await rules.markBubbleShown(DiscoveryFeature.solar);
    await rules.markBubbleDismissed(DiscoveryFeature.solar);

    // 2nd dismissal sets 60-day per-feature wait for solar.
    now = now.add(const Duration(days: 59));
    // Re-open the other features within 14 days so Group 4 doesn't mask solar's cooldown check.
    for (final f in [...DiscoveryFeature.group2, ...DiscoveryFeature.group3]) {
      if (f != DiscoveryFeature.solar) await rules.markOpened(f);
    }
    expect(await rules.pickBubble(const DiscoveryContext()), isNull);

    now = now.add(const Duration(days: 1)); // Day 60 from 2nd dismissal
    final p3 = await rules.pickBubble(const DiscoveryContext());
    expect(p3?.feature, DiscoveryFeature.solar);
  });

  test('2 dismissals in a row enforce 7 quiet days; Show me resets streak', () async {
    // Dismiss feature A on day 0.
    await rules.markBubbleShown(DiscoveryFeature.solar);
    await rules.markBubbleDismissed(DiscoveryFeature.solar);

    // Day 1: bubble can still show another feature (streak is 1).
    now = now.add(const Duration(days: 1));
    final second = await rules.pickBubble(const DiscoveryContext());
    expect(second, isNotNull);
    await rules.markBubbleShown(second!.feature);
    await rules.markBubbleDismissed(second.feature);

    // Days 2..7 (diff < 7 from day 1): quiet!
    for (var d = 1; d <= 6; d++) {
      now = DateTime(2026, 1, 11 + d, 10);
      expect(await rules.pickBubble(const DiscoveryContext()), isNull);
    }

    // Day 8 (diff == 7 from day 1): allowed again.
    now = DateTime(2026, 1, 18, 10);
    final third = await rules.pickBubble(const DiscoveryContext());
    expect(third, isNotNull);

    // Dismiss once, then open with Show me -> streak resets to 0.
    await rules.markBubbleShown(third!.feature);
    await rules.markBubbleDismissed(third.feature);
    now = now.add(const Duration(days: 1));
    final fourth = await rules.pickBubble(const DiscoveryContext());
    expect(fourth, isNotNull);
    await rules.markBubbleShown(fourth!.feature);
    await rules.markBubbleOpened(fourth.feature);

    // Next dismissal is only streak = 1, so next day is NOT quiet.
    now = now.add(const Duration(days: 1));
    final fifth = await rules.pickBubble(const DiscoveryContext());
    expect(fifth, isNotNull);
    await rules.markBubbleShown(fifth!.feature);
    await rules.markBubbleDismissed(fifth.feature);

    now = now.add(const Duration(days: 1));
    expect(await rules.pickBubble(const DiscoveryContext()), isNotNull);
  });

  test('muhurta bubble flags needsPremium only when user is not premium', () async {
    for (final f in DiscoveryFeature.group2) {
      if (f != DiscoveryFeature.muhurta) await rules.markOpened(f);
    }
    final freePick = await rules.pickBubble(const DiscoveryContext(isPremium: false));
    expect(freePick?.feature, DiscoveryFeature.muhurta);
    expect(freePick?.needsPremium, isTrue);

    final paidPick = await rules.pickBubble(const DiscoveryContext(isPremium: true));
    expect(paidPick?.feature, DiscoveryFeature.muhurta);
    expect(paidPick?.needsPremium, isFalse);
  });

  test('discovery notifications: never-opened subset, 1/week, daytime hour, cancel on open, stop after 2 ignored', () async {
    // 9:00 AM today -> schedules for today at 14:00 (daytime).
    final s1 = await rules.syncAndPlanNotification(allowed: true);
    expect(s1.plan, isNotNull);
    expect(DiscoveryFeature.notificationEligible, contains(s1.plan!.feature));
    expect(s1.plan!.scheduledAt, DateTime(2026, 1, 10, 14, 0));

    // If user opens that feature before 14:00, pending notification is cancelled and another feature is planned for >=7 days or next eligible slot.
    final cancelled = await rules.markOpened(s1.plan!.feature);
    expect(cancelled, isTrue);

    // Plan for another never-opened feature; let it fire and be ignored twice.
    final s2 = await rules.syncAndPlanNotification(allowed: true);
    expect(s2.plan, isNotNull);
    final ignoredTarget = s2.plan!.feature;

    // Force only ignoredTarget left eligible for notifications by opening the others.
    for (final f in DiscoveryFeature.notificationEligible) {
      if (f != ignoredTarget) await rules.markOpened(f);
    }

    // Re-sync after s2 fire time passes without opening (ignored #1).
    now = DateTime(2026, 1, 10, 15, 0);
    final s3 = await rules.syncAndPlanNotification(allowed: true);
    // Same week gap -> must wait 7 days from 2026-01-10 -> 2026-01-17 14:00!
    expect(s3.plan, isNotNull);
    expect(s3.plan!.feature, ignoredTarget);
    expect(s3.plan!.scheduledAt, DateTime(2026, 1, 17, 14, 0));

    // Re-sync after 2nd scheduled notification fires without opening (ignored #2).
    now = DateTime(2026, 1, 17, 15, 0);
    final s4 = await rules.syncAndPlanNotification(allowed: true);
    // Stopped after 2 ignored!
    expect(s4.plan, isNull);
  });

  test('notification never shares a day with a bubble for same feature or an extra server push', () async {
    // Only solar eligible for notification.
    for (final f in DiscoveryFeature.notificationEligible) {
      if (f != DiscoveryFeature.solar) await rules.markOpened(f);
    }
    // Bubble already showed solar today -> notification must not schedule solar on today.
    await rules.markBubbleShown(DiscoveryFeature.solar);
    final s1 = await rules.syncAndPlanNotification(allowed: true);
    expect(s1.plan, isNotNull);
    expect(s1.plan!.scheduledAt, DateTime(2026, 1, 11, 14, 0));

    // Now an extra server push arrives on 2026-01-11 -> existing notification cancelled and moved off 2026-01-11.
    now = DateTime(2026, 1, 11, 8, 30);
    final cancelToday = await rules.recordExtraPushDay();
    expect(cancelToday, isTrue);

    final s2 = await rules.syncAndPlanNotification(allowed: true);
    expect(s2.plan, isNotNull);
    expect(s2.plan!.scheduledAt, DateTime(2026, 1, 12, 14, 0));
  });

  test('isExtraPushAction excludes daily planet:* reminders, dhruv, and null/empty', () {
    expect(isExtraPushAction(null), isFalse);
    expect(isExtraPushAction(''), isFalse);
    expect(isExtraPushAction('dhruv'), isFalse);
    expect(isExtraPushAction('planet:career'), isFalse);
    expect(isExtraPushAction('planet:mind'), isFalse);

    expect(isExtraPushAction('fasts'), isTrue);
    expect(isExtraPushAction('week'), isTrue);
    expect(isExtraPushAction('sky'), isTrue);
    expect(isExtraPushAction('worship'), isTrue);
    expect(isExtraPushAction('calendar'), isTrue);
    expect(isExtraPushAction('chart'), isTrue);
    expect(isExtraPushAction('sounds'), isTrue);
  });

  test('daily reminder in inbox every morning for two weeks still schedules and fires discovery notification', () async {
    final firedAt = <DateTime>[];
    DiscoveryNotificationPlan? activePlan;

    for (var dayOffset = 0; dayOffset < 14; dayOffset++) {
      final morning = DateTime(2026, 1, 10 + dayOffset, 8, 30);

      // If previous activePlan fired before this morning (at 14:00 of its day), record it fired!
      if (activePlan != null && !activePlan.scheduledAt.isAfter(morning)) {
        firedAt.add(activePlan.scheduledAt);
      }

      now = morning;
      // Daily morning reminder arrives in inbox every day (planet:career) and on some days dhruv/null.
      final inboxActions = ['planet:career', 'dhruv', null, ''];
      for (final action in inboxActions) {
        if (isExtraPushAction(action)) {
          await rules.recordExtraPushDay(morning);
        }
      }

      final sync = await rules.syncAndPlanNotification(allowed: true);
      if (sync.cancelExisting) {
        activePlan = null;
      }
      if (sync.plan != null) {
        activePlan = sync.plan;
      }
    }

    // Both week 1 (Jan 10 14:00) and week 2 (Jan 17 14:00) fired without being postponed by daily reminders.
    expect(firedAt, [
      DateTime(2026, 1, 10, 14, 0),
      DateTime(2026, 1, 17, 14, 0),
    ]);
  });
}
