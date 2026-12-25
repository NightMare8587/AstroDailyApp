import 'dart:async';

import 'package:astrodaily/core/app_moments/app_moments.dart';
import 'package:astrodaily/core/app_moments/moment_rules.dart';
import 'package:astrodaily/features/sky/sky_sensor.dart';
import 'package:astrodaily/features/sky/solar_model.dart';
import 'package:astrodaily/features/sky/solar_page.dart';
import 'package:astrodaily/features/sky/solar_web.dart';
import 'package:astrodaily/features/worship/worship_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

class MemoryMomentStorage implements MomentStorage {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String v) async => value = v;
}

class FakeReviewPlatform extends AppReviewPlatform {
  bool available = true;
  int availableCalls = 0;
  int reviews = 0;
  int stores = 0;
  @override
  Future<bool> isAvailable() async {
    availableCalls++;
    return available;
  }
  @override
  Future<void> requestReview() async => reviews++;
  @override
  Future<void> openStoreListing() async => stores++;
}

class FakeUpdatePlatform extends AppUpdatePlatform {
  AppUpdateInfoData? info;
  int checks = 0;
  int flexibleStarts = 0;
  int completes = 0;
  int immediateStarts = 0;
  bool flexibleAccepted = true;
  bool immediateAccepted = true;
  final statuses = StreamController<AppUpdateInstallStatus>.broadcast();
  @override
  Future<AppUpdateInfoData?> checkForUpdate() async {
    checks++;
    return info;
  }
  @override
  Stream<AppUpdateInstallStatus> get installStatusStream => statuses.stream;
  @override
  Future<bool> startFlexibleUpdate() async {
    flexibleStarts++;
    return flexibleAccepted;
  }
  @override
  Future<void> completeFlexibleUpdate() async => completes++;
  @override
  Future<bool> performImmediateUpdate() async {
    immediateStarts++;
    return immediateAccepted;
  }
}

class _FakeSolarWeb implements SolarWebController {
  _FakeSolarWeb(this.callbacks);
  final SolarWebCallbacks callbacks;
  @override
  Widget build(BuildContext context) => const SizedBox(key: ValueKey('h-fake-web'));
  @override
  Future<void> setLocation(SolarLocation? location) async {}
  @override
  Future<void> setSensor(SkyOrientation orientation) async {}
  @override
  Future<bool> handleBack() async => false;
  @override
  Future<void> configure(SolarConfig config) async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> resume() async {}
  @override
  Future<void> reload() async {}
  @override
  void dispose() {}
  void ready() => callbacks.onMessage('{"type":"ready"}');
}

AppUpdateInfoData info({int? staleness = 2, int priority = 0, bool flexible = true, bool immediate = false}) =>
    AppUpdateInfoData(
      available: true,
      flexibleAllowed: flexible,
      immediateAllowed: immediate,
      stalenessDays: staleness,
      priority: priority,
      installStatus: AppUpdateInstallStatus.unknown,
    );

Future<MemoryMomentStorage> eligibleStorage() async {
  final store = MemoryMomentStorage();
  var clock = DateTime(2026, 1, 1, 10);
  final rules = MomentRules(() => clock, store);
  await rules.recordOpen();
  await rules.recordOpen();
  clock = DateTime(2026, 1, 2, 10);
  await rules.recordOpen();
  clock = DateTime(2026, 1, 3, 10);
  await rules.recordOpen();
  clock = DateTime(2026, 1, 4, 10);
  await rules.recordOpen(); // 5 opens on 4 days, first open 3 days ago
  return store;
}

void main() {
  testWidgets('neither in-app review nor in-app update appears or calls Play on app launch', (tester) async {
    final review = FakeReviewPlatform();
    final update = FakeUpdatePlatform()..info = info();
    addTearDown(update.statuses.close);
    await pumpApp(
      tester,
      prefs: {'rashi': 4},
      overrides: [
        appReviewPlatformProvider.overrideWithValue(review),
        appUpdatePlatformProvider.overrideWithValue(update),
      ],
    );
    expect(review.availableCalls, 0);
    expect(review.reviews, 0);
    expect(update.checks, 0);
    expect(find.byKey(const ValueKey('update-ready-bar')), findsNothing);
  });

  testWidgets('a quiet update offer can appear after a tab change; flexible download shows the ready bar and restarts', (tester) async {
    final review = FakeReviewPlatform();
    final update = FakeUpdatePlatform()..info = info();
    addTearDown(update.statuses.close);
    await pumpApp(
      tester,
      prefs: {'rashi': 4},
      overrides: [
        appReviewPlatformProvider.overrideWithValue(review),
        appUpdatePlatformProvider.overrideWithValue(update),
      ],
    );
    await tester.tap(find.byKey(const ValueKey('tab-1')));
    await tester.pumpAndSettle();
    expect(update.checks, 1);
    expect(update.flexibleStarts, 1);
    expect(analyticsLog.events, contains('update_offered {type: flexible}'));
    expect(analyticsLog.events, contains('update_accepted {type: flexible}'));
    // Play reports success only once the download has finished, so the bar is ready without another event.
    expect(find.byKey(const ValueKey('update-ready-bar')), findsOneWidget);
    expect(find.text('Update ready — Restart'), findsOneWidget);
    expect(analyticsLog.events, isNot(contains('update_installed')));
    await tester.tap(find.byKey(const ValueKey('update-ready-bar')));
    await tester.pump();
    expect(update.completes, 1);
    expect(analyticsLog.events, contains('update_installed'));
  });

  testWidgets('a quiet update check can happen after about 30 seconds of use on Today', (tester) async {
    final update = FakeUpdatePlatform()..info = info();
    addTearDown(update.statuses.close);
    await pumpApp(
      tester,
      prefs: {'rashi': 4},
      overrides: [
        appReviewPlatformProvider.overrideWithValue(FakeReviewPlatform()),
        appUpdatePlatformProvider.overrideWithValue(update),
      ],
    );
    expect(update.checks, 0);
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    expect(update.checks, 1);
    expect(update.flexibleStarts, 1);
  });

  testWidgets('the update-ready bar is in Hindi too', (tester) async {
    final update = FakeUpdatePlatform()..info = info();
    addTearDown(update.statuses.close);
    await pumpApp(
      tester,
      prefs: {'rashi': 4, 'lang': 'hi'},
      overrides: [
        appReviewPlatformProvider.overrideWithValue(FakeReviewPlatform()),
        appUpdatePlatformProvider.overrideWithValue(update),
      ],
    );
    await tester.tap(find.byKey(const ValueKey('tab-1')));
    await tester.pumpAndSettle();
    update.statuses.add(AppUpdateInstallStatus.downloaded);
    await tester.pump();
    await tester.pump();
    expect(find.text('अपडेट तैयार है — रीस्टार्ट करें'), findsOneWidget);
  });

  testWidgets('priority 5 uses the immediate update flow only; all failures are silent', (tester) async {
    final update = FakeUpdatePlatform()..info = info(priority: 5, immediate: true);
    addTearDown(update.statuses.close);
    await pumpApp(
      tester,
      prefs: {'rashi': 4},
      overrides: [
        appReviewPlatformProvider.overrideWithValue(FakeReviewPlatform()),
        appUpdatePlatformProvider.overrideWithValue(update),
      ],
    );
    await tester.tap(find.byKey(const ValueKey('tab-1')));
    await tester.pumpAndSettle();
    expect(update.immediateStarts, 1);
    expect(update.flexibleStarts, 0);
    expect(analyticsLog.events, contains('update_offered {type: immediate}'));
    expect(analyticsLog.events, contains('update_accepted {type: immediate}'));
    expect(analyticsLog.events, contains('update_installed'));

    // A failed Play check is silent (sideloaded or no Play Store).
    final failed = FakeUpdatePlatform(); // checkForUpdate returns null
    addTearDown(failed.statuses.close);
    await pumpApp(
      tester,
      prefs: {'rashi': 4},
      overrides: [
        appReviewPlatformProvider.overrideWithValue(FakeReviewPlatform()),
        appUpdatePlatformProvider.overrideWithValue(failed),
      ],
    );
    await tester.tap(find.byKey(const ValueKey('tab-1')));
    await tester.pumpAndSettle();
    expect(failed.checks, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('update check is not offered in chat or sounds, and works after moving to another tab', (tester) async {
    final update = FakeUpdatePlatform()..info = info();
    addTearDown(update.statuses.close);
    await pumpApp(
      tester,
      prefs: {'rashi': 4},
      overrides: [
        appReviewPlatformProvider.overrideWithValue(FakeReviewPlatform()),
        appUpdatePlatformProvider.overrideWithValue(update),
      ],
    );
    await tester.tap(find.byKey(const ValueKey('tab-2')));
    await tester.pumpAndSettle();
    expect(update.checks, 0); // chat
    await tester.pump(const Duration(seconds: 31));
    expect(update.checks, 0); // the 30s timer does not offer in chat either
    await tester.tap(find.byKey(const ValueKey('tab-3')));
    await tester.pumpAndSettle();
    expect(update.checks, 0); // sounds
    await tester.tap(find.byKey(const ValueKey('tab-1')));
    await tester.pumpAndSettle();
    expect(update.checks, 1); // a tab change to a safe screen asks Play quietly
  });

  testWidgets('Me tab Rate AstroDaily opens the Play listing without calling the review API', (tester) async {
    final review = FakeReviewPlatform();
    await pumpApp(
      tester,
      prefs: {'rashi': 4},
      overrides: [
        appReviewPlatformProvider.overrideWithValue(review),
        appUpdatePlatformProvider.overrideWithValue(FakeUpdatePlatform()),
      ],
    );
    await tapKey(tester, const ValueKey('tab-4'));
    expect(find.text('Rate AstroDaily'), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const ValueKey('me-rate')), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const ValueKey('me-rate')));
    await tester.pump();
    expect(review.stores, 1);
    expect(review.reviews, 0);
  });

  testWidgets('Me tab says Rate AstroDaily in Hindi', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4, 'lang': 'hi'});
    await tapKey(tester, const ValueKey('tab-4'));
    expect(find.text('AstroDaily को रेट करें'), findsOneWidget);
  });

  testWidgets('the 3rd Dhruv reply read asks for review once eligibility rules pass', (tester) async {
    final store = await eligibleStorage();
    final review = FakeReviewPlatform();
    final update = FakeUpdatePlatform();
    addTearDown(update.statuses.close);
    final clock = DateTime(2026, 1, 4, 10);
    await pumpApp(
      tester,
      prefs: {'rashi': 4},
      overrides: [
        momentStorageProvider.overrideWithValue(store),
        momentClockProvider.overrideWithValue(() => clock),
        appReviewPlatformProvider.overrideWithValue(review),
        appUpdatePlatformProvider.overrideWithValue(update),
      ],
    );
    await tapKey(tester, const ValueKey('tab-2'));
    for (final text in ['first', 'second', 'third']) {
      await tester.enterText(find.byKey(const ValueKey('ask-input')), text);
      await tapKey(tester, const ValueKey('ask-send'));
    }
    expect(review.reviews, 0); // not while the answer has only just appeared
    await tester.pump(const Duration(seconds: 9));
    await tester.pumpAndSettle();
    expect(review.reviews, 1);
    expect(analyticsLog.events, contains('review_requested {trigger: dhruvReplyRead}'));
  });

  testWidgets('a finished japa count asks for review once eligibility rules pass', (tester) async {
    final store = await eligibleStorage();
    final review = FakeReviewPlatform();
    final update = FakeUpdatePlatform();
    addTearDown(update.statuses.close);
    tester.view.physicalSize = const Size(1080, 4200);
    addTearDown(tester.view.resetPhysicalSize);
    await pumpApp(
      tester,
      prefs: {'rashi': 4},
      overrides: [
        momentStorageProvider.overrideWithValue(store),
        momentClockProvider.overrideWithValue(() => DateTime(2026, 1, 4, 10)),
        appReviewPlatformProvider.overrideWithValue(review),
        appUpdatePlatformProvider.overrideWithValue(update),
      ],
    );
    tester.state<NavigatorState>(find.byType(Navigator).first).push(
      MaterialPageRoute<void>(builder: (_) => WorshipPage(now: DateTime(2026, 1, 4))),
    );
    await tester.pumpAndSettle();
    for (var i = 0; i < 108; i++) {
      await tester.tap(find.byKey(const ValueKey('japa-tap')));
    }
    await tester.pump();
    expect(review.reviews, 1);
    expect(analyticsLog.events, contains('review_requested {trigger: japaDone}'));
  });

  testWidgets('returning from the 3D solar system after some seconds asks for review once eligibility rules pass', (tester) async {
    final store = await eligibleStorage();
    final review = FakeReviewPlatform();
    final update = FakeUpdatePlatform();
    addTearDown(update.statuses.close);
    var clock = DateTime(2026, 1, 4, 10);
    _FakeSolarWeb? web;
    await pumpApp(
      tester,
      prefs: {'rashi': 4},
      overrides: [
        momentStorageProvider.overrideWithValue(store),
        momentClockProvider.overrideWithValue(() => clock),
        appReviewPlatformProvider.overrideWithValue(review),
        appUpdatePlatformProvider.overrideWithValue(update),
        solarWebFactoryProvider.overrideWithValue((callbacks) => web = _FakeSolarWeb(callbacks)),
      ],
    );
    tester.state<NavigatorState>(find.byType(Navigator).first).push(
      MaterialPageRoute<void>(builder: (_) => const SolarPage(source: 'today')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    web!.ready();
    await tester.pump();
    clock = clock.add(const Duration(seconds: 6));
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(review.reviews, 1);
    expect(analyticsLog.events, contains('review_requested {trigger: solarReturn}'));
  });
}
