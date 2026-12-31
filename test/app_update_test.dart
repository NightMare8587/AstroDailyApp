import 'dart:async';
import 'dart:convert';

import 'package:astrodaily/core/api/api_client.dart';
import 'package:astrodaily/core/app_moments/app_moments.dart';
import 'package:astrodaily/core/app_moments/moment_rules.dart';
import 'package:astrodaily/core/state/billing.dart';
import 'package:astrodaily/features/premium/paywall_price.dart';
import 'package:astrodaily/features/premium/purchase.dart';
import 'package:astrodaily/core/billing/store.dart';
import 'package:astrodaily/core/api/billing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'app_moments_test.dart' show FakeReviewPlatform, FakeUpdatePlatform, MemoryMomentStorage, info;
import 'helpers.dart';
import 'quick_ask_test.dart' show appContainer;

AppUpdateInfoData hardInfo({bool available = true, bool immediate = true, bool inProgress = false}) => AppUpdateInfoData(
      available: available,
      flexibleAllowed: true,
      immediateAllowed: immediate,
      stalenessDays: 0,
      priority: 0,
      installStatus: AppUpdateInstallStatus.unknown,
      inProgress: inProgress,
    );

/// A payment sheet that stays open until the test closes it.
class _SheetStore implements Store {
  final closed = Completer<String?>();

  @override
  Future<Map<String, StoreOffer>> offers() async => const {};

  @override
  Future<String?> purchase(Plan plan, {required bool trial, required Future<bool> Function() confirm}) => closed.future;

  @override
  Future<void> complete(String token) async {}

  @override
  Future<List<String>> unfinished() async => const [];
}

void main() {
  const page = ValueKey('update-required');
  const button = ValueKey('update-required-button');
  late FakeUpdatePlatform play;
  late DateTime clock;

  setUp(() {
    play = FakeUpdatePlatform()..info = hardInfo();
    clock = DateTime(2026, 1, 4, 10);
  });

  List<Override> overrides({String version = '1.0.0+20'}) => [
        appReviewPlatformProvider.overrideWithValue(FakeReviewPlatform()),
        appUpdatePlatformProvider.overrideWithValue(play),
        appVersionProvider.overrideWithValue(version),
        momentClockProvider.overrideWithValue(() => clock),
        momentStorageProvider.overrideWithValue(MemoryMomentStorage()),
      ];

  FakeApi server(UpdateMode mode) => FakeApi()..updateAnswer = mode;

  Future<void> resume(WidgetTester tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  }

  int offered() => analyticsLog.events.where((e) => e == 'update_offered {type: hard}').length;

  test('updateMode reads the answer and fails open', () async {
    Uri? asked;
    ApiClient answering(Future<http.Response> Function(http.Request) f) => ApiClient(client: MockClient(f), baseUrl: 'https://x');
    final ok = answering((r) async {
      asked = r.url;
      return http.Response(jsonEncode({'mode': 'hard'}), 200);
    });
    expect(await ok.updateMode(20), UpdateMode.hard);
    expect(asked.toString(), 'https://x/v1/app/update?platform=android&build=20');
    expect(await answering((_) async => http.Response('{"mode":"soft"}', 200)).updateMode(20), UpdateMode.soft);
    for (final bad in ['{"mode":"later"}', '{}', '[]', 'nonsense']) {
      expect(await answering((_) async => http.Response(bad, 200)).updateMode(20), UpdateMode.none);
    }
    expect(await answering((_) async => http.Response('{"mode":"hard"}', 500)).updateMode(20), UpdateMode.none);
    expect(await answering((_) async => throw http.ClientException('offline')).updateMode(20), UpdateMode.none);
  });

  testWidgets('hard: Play updates at launch; accepted leaves no page', (tester) async {
    final api = server(UpdateMode.hard);
    await pumpApp(tester, api: api, overrides: overrides());
    expect(api.updateAsks, [20]);
    expect(play.immediateStarts, 1);
    expect(find.byKey(page), findsNothing);
    expect(offered(), 1);
    expect(analyticsLog.events, contains('update_accepted {type: hard}'));
    expect(analyticsLog.events, contains('update_installed {type: hard}'));
  });

  testWidgets('hard: backing out covers the app, Back does nothing, the button tries again', (tester) async {
    play.immediateAccepted = false;
    await pumpApp(tester, api: server(UpdateMode.hard), overrides: overrides());
    expect(find.byKey(page), findsOneWidget);
    expect(find.text('Update AstroDaily'), findsOneWidget);
    expect(find.byKey(const ValueKey('tab-1')).hitTestable(), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(page), findsOneWidget);
    expect(find.byKey(const ValueKey('back-exit-toast')), findsNothing);
    await tester.tap(find.byKey(button));
    await tester.pumpAndSettle();
    expect(play.immediateStarts, 2);
    expect(find.byKey(page), findsOneWidget);
    await resume(tester);
    clock = clock.add(const Duration(minutes: 11));
    await resume(tester);
    expect(play.immediateStarts, 2); // a resume alone never reopens Play's screen
    expect(offered(), 1);
    play.immediateAccepted = true;
    await tester.tap(find.byKey(button));
    await tester.pumpAndSettle();
    expect(find.byKey(page), findsNothing);
  });

  testWidgets('hard: the page covers pushed pages too and works signed out', (tester) async {
    play.immediateAccepted = false;
    await pumpAuthApp(tester, api: server(UpdateMode.hard), overrides: overrides());
    expect(find.byKey(page), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('pushed'))));
    await tester.pumpAndSettle();
    expect(find.byKey(page), findsOneWidget);
    expect(find.text('pushed').hitTestable(), findsNothing);
  });

  testWidgets('hard: a resume removes the page once the server or Play stops asking', (tester) async {
    play.immediateAccepted = false;
    final api = server(UpdateMode.hard);
    await pumpApp(tester, api: api, overrides: overrides());
    api.updateAnswer = UpdateMode.none;
    await resume(tester);
    expect(find.byKey(page), findsNothing);
    api.updateAnswer = UpdateMode.hard;
    clock = clock.add(const Duration(minutes: 11));
    await resume(tester);
    expect(play.immediateStarts, 2); // no longer covered, so Play's screen opens again
    expect(find.byKey(page), findsOneWidget);
  });

  testWidgets('hard: a resume removes the page when Play has no update any more', (tester) async {
    play.immediateAccepted = false;
    await pumpApp(tester, api: server(UpdateMode.hard), overrides: overrides());
    play.info = hardInfo(available: false);
    await resume(tester);
    expect(find.byKey(page), findsNothing);
  });

  testWidgets('hard: resumes ask at most once in 10 minutes', (tester) async {
    final api = server(UpdateMode.none);
    await pumpApp(tester, api: api, overrides: overrides());
    clock = clock.add(const Duration(minutes: 9));
    await resume(tester);
    expect(api.updateAsks.length, 1);
    clock = clock.add(const Duration(minutes: 2));
    await resume(tester);
    expect(api.updateAsks.length, 2);
  });

  testWidgets('hard: without a Play update or immediate permission the app opens normally', (tester) async {
    for (final i in [hardInfo(available: false), hardInfo(immediate: false), null]) {
      play.info = i;
      await pumpApp(tester, api: server(UpdateMode.hard), overrides: overrides());
      expect(play.immediateStarts, 0);
      expect(find.byKey(page), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('hard: an interrupted update is resumed', (tester) async {
    play.info = hardInfo(available: false, inProgress: true);
    play.immediateAccepted = false;
    await pumpApp(tester, api: server(UpdateMode.hard), overrides: overrides());
    expect(play.immediateStarts, 1);
    await resume(tester); // right after Play's screen closed: not again
    expect(play.immediateStarts, 1);
    clock = clock.add(const Duration(minutes: 1));
    await resume(tester);
    expect(play.immediateStarts, 2);
  });

  testWidgets('the app does not wait for the server, and a version without a build number does not ask', (tester) async {
    final api = server(UpdateMode.hard)..holdUpdateAnswer = Completer<void>();
    await pumpApp(tester, api: api, overrides: overrides());
    expect(find.byKey(const ValueKey('tab-1')).hitTestable(), findsOneWidget);
    expect(play.checks, 0);
    api.holdUpdateAnswer!.complete();
    await tester.pumpAndSettle();
    expect(play.immediateStarts, 1);
    await tester.pumpWidget(const SizedBox());

    for (final version in ['1.0.0', '1.0.0+x']) {
      final other = server(UpdateMode.hard);
      await pumpApp(tester, api: other, overrides: overrides(version: version));
      expect(other.updateAsks, isEmpty);
      await tester.pumpWidget(const SizedBox());
    }
    expect(play.immediateStarts, 1);
  });

  testWidgets('hard: never during a purchase, even when the payment sheet closing resumes the app', (tester) async {
    final api = server(UpdateMode.none)..sub = const Subscription(premium: false, provider: 'fake');
    final sheet = _SheetStore();
    play.immediateAccepted = false;
    await pumpApp(tester, api: api, overrides: [...overrides(), storeProvider('fake').overrideWithValue(sheet)]);
    late BuildContext context;
    late WidgetRef ref;
    tester.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute<void>(
          builder: (_) => Consumer(builder: (c, r, _) {
            context = c;
            ref = r;
            return const Scaffold();
          }),
        ));
    await tester.pumpAndSettle();
    final buying = purchasePlan(context, ref,
        plans: api.plansResult, plan: api.plansResult.plans.first, price: PaywallPrice.fake(49), trial: false, source: 'test');
    api.updateAnswer = UpdateMode.hard;
    clock = clock.add(const Duration(minutes: 11));
    await resume(tester);
    expect(play.immediateStarts, 0);
    expect(find.byKey(page), findsNothing);
    sheet.closed.complete(null); // closed without paying
    expect(await buying, isFalse);
    await tester.pumpAndSettle();
    expect(play.immediateStarts, 1);
    expect(find.byKey(page), findsOneWidget);
  });

  testWidgets('hard: an answer that arrives during a purchase waits for it to end', (tester) async {
    final api = server(UpdateMode.hard)..holdUpdateAnswer = Completer<void>();
    await pumpApp(tester, api: api, overrides: overrides());
    final updates = appContainer(tester).read(appMomentsProvider.notifier)..purchaseStarted();
    api.holdUpdateAnswer!.complete();
    await tester.pumpAndSettle();
    expect(play.immediateStarts, 0);
    updates.purchaseEnded();
    await tester.pumpAndSettle();
    expect(play.immediateStarts, 1);
  });

  testWidgets('soft: a flexible update with no waiting days, once in 3 days, never in chat', (tester) async {
    play.info = info(staleness: null, priority: 5, immediate: true);
    await pumpApp(tester, api: server(UpdateMode.soft), prefs: {'rashi': 4}, overrides: overrides());
    expect(play.checks, 0); // nothing at launch
    await tester.tap(find.byKey(const ValueKey('tab-2')));
    await tester.pumpAndSettle();
    expect(play.flexibleStarts, 0);
    await tester.tap(find.byKey(const ValueKey('tab-1')));
    await tester.pumpAndSettle();
    expect(play.flexibleStarts, 1);
    expect(play.immediateStarts, 0);
    expect(analyticsLog.events, contains('update_offered {type: soft}'));
    expect(analyticsLog.events, contains('update_accepted {type: soft}'));
    await tester.tap(find.byKey(const ValueKey('update-ready-bar')));
    await tester.pump();
    expect(analyticsLog.events, contains('update_installed {type: soft}'));
  });

  test('soft keeps the 3-day cooldown', () async {
    final rules = MomentRules(() => clock, MemoryMomentStorage());
    Future<UpdateOffer> decide() => rules.decideUpdate(
        available: true, stalenessDays: null, immediateAllowed: true, flexibleAllowed: true, priority: 0, soft: true);
    expect(await decide(), UpdateOffer.flexible);
    await rules.markUpdateOffered();
    clock = clock.add(const Duration(days: 2));
    expect(await decide(), UpdateOffer.none);
    clock = clock.add(const Duration(days: 1));
    expect(await decide(), UpdateOffer.flexible);
  });

  testWidgets('the page is in Hindi and fits 320 px at 200% text', (tester) async {
    play.immediateAccepted = false;
    final ours = <FlutterErrorDetails>[];
    final report = FlutterError.onError!;
    // The screen underneath is not what is measured here: only errors from the update page count.
    FlutterError.onError = (details) {
      if (details.toString().contains('update_gate.dart')) ours.add(details);
    };
    addTearDown(() => FlutterError.onError = report);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final lang in ['en', 'hi']) {
      final api = server(UpdateMode.none);
      await pumpApp(tester, api: api, prefs: {'lang': lang}, overrides: overrides());
      tester.view.physicalSize = const Size(960, 1704);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      api.updateAnswer = UpdateMode.hard;
      clock = clock.add(const Duration(minutes: 11));
      await resume(tester);
      await tester.ensureVisible(find.byKey(button));
      await tester.pumpAndSettle();
      expect(find.byKey(button).hitTestable(), findsOneWidget);
      expect(find.text(lang == 'hi' ? 'अपडेट करें' : 'Update'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    }
    FlutterError.onError = report;
    expect(ours, isEmpty);
  });
}
