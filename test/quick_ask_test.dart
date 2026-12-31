import 'dart:async';

import 'package:astrodaily/core/api/api_client.dart';
import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/api/chat.dart';
import 'package:astrodaily/core/auth/session.dart';
import 'package:astrodaily/core/auth/token_store.dart';
import 'package:astrodaily/core/billing/store.dart';
import 'package:astrodaily/core/notifications/quick_ask.dart';
import 'package:astrodaily/core/state/ask.dart';
import 'package:astrodaily/core/state/auth.dart';
import 'package:astrodaily/core/state/billing.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers.dart';

class _ChatApi extends FakeApi {
  int loads = 0;
  Future<ChatHistory>? nextReload;

  @override
  Future<ChatHistory> chatHistory() async {
    loads++;
    if (loads == 1) return super.chatHistory();
    if (nextReload case final pending?) return pending;
    return ChatHistory(
      id: 'chat',
      messages: const [
        ChatMessage(role: 'assistant', text: 'Answer from the notification'),
      ],
    );
  }
}

void resumeApp(WidgetTester tester) {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
}

ProviderContainer appContainer(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final now = DateTime.utc(2026, 12, 24);
  final token = (
    token: 'ask-only',
    expiresAt: now.add(const Duration(days: 30)),
  );
  final calls = <MethodCall>[];

  void mockChannel(FutureOr<Object?> Function(MethodCall) handle) {
    messenger.setMockMethodCallHandler(quickAskChannel, (call) async {
      calls.add(call);
      return handle(call);
    });
  }

  tearDown(() {
    calls.clear();
    messenger.setMockMethodCallHandler(quickAskChannel, null);
  });

  const copy = {
    'en': (
      'Quick reply notification',
      'Keep a box in your notification bar to ask Dhruv anytime.',
    ),
    'hi': (
      'तुरंत जवाब वाली सूचना',
      'ध्रुव से कभी भी पूछने के लिए सूचना पट्टी में एक बॉक्स रखें।',
    ),
  };
  for (final MapEntry(:key, :value) in copy.entries) {
    testWidgets('Me shows the whole Quick Ask row at 393 px in $key', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 873);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      mockChannel((_) => null);
      await pumpApp(
        tester,
        prefs: {'rashi': 4, 'lang': key},
        overrides: [
          quickAskChannelProvider.overrideWithValue(quickAskChannel),
          pushServiceProvider.overrideWithValue(FakePush()),
        ],
      );

      await tapKey(tester, const ValueKey('tab-4'));
      final toggle = find.byKey(const ValueKey('me-quick-ask'));
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      expect(toggle.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      for (final text in [value.$1, value.$2]) {
        final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
        expect(paragraph.didExceedMaxLines, isFalse);
        // Wrapped lines can include trailing whitespace outside the text column.
        final boxes = [
          for (final word in RegExp(r'\S+').allMatches(text))
            ...paragraph.getBoxesForSelection(
              TextSelection(baseOffset: word.start, extentOffset: word.end),
            ),
        ];
        expect(boxes, isNotEmpty);
        expect(
          boxes.every(
            (box) => box.left >= 0 && box.right <= paragraph.size.width + 0.01,
          ),
          isTrue,
          reason: '$text rendered within ${paragraph.size}: $boxes',
        );
      }
      for (final key in [
        'me-daily-reminder',
        'me-transit-alerts',
        'me-extra-tips',
        'me-worship',
        'me-offers',
      ]) {
        final earlier = find.byKey(ValueKey(key));
        expect(
          tester.getCenter(earlier).dy,
          lessThan(tester.getCenter(toggle).dy),
        );
      }
    });
  }

  test(
    'mints a dedicated token with the signed-in session and parses expiry',
    () async {
      final session = Session(
        store: MemoryTokenStore(),
        baseUrl: 'https://api.test',
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/v1/me/ask-token');
          expect(request.headers['Authorization'], 'Bearer access');
          return http.Response(
            '{"token":"ask-only","expires_at":"${token.expiresAt.toIso8601String()}"}',
            200,
          );
        }),
        onSignedOut: () {},
      );
      await session.setTokens(
        access: 'access',
        refresh: 'refresh',
        expiresInSeconds: 900,
      );
      expect(await ApiClient(session: session).askToken(), token);
    },
  );

  test(
    'reuses a fresh native token and renews one that is old or near expiry',
    () async {
      var config = <String, int>{
        'issuedAt':
            now.subtract(const Duration(days: 1)).millisecondsSinceEpoch,
        'expiresAt': token.expiresAt.millisecondsSinceEpoch,
      };
      mockChannel((call) => call.method == 'prepare' ? config : null);
      final sync = QuickAskSync(
        quickAskChannel,
        () async => token,
        now: () => now,
      );
      await sync.sync(owner: 'u1', lang: 'hi', reopen: true);
      expect(calls.map((c) => c.method), ['prepare']);
      expect(calls.single.arguments, containsPair('lang', 'hi'));
      expect(calls.single.arguments, containsPair('reopen', true));
      expect(calls.single.arguments, containsPair('clearCap', true));

      config = {
        ...config,
        'issuedAt':
            now.subtract(const Duration(days: 7)).millisecondsSinceEpoch,
      };
      await sync.sync(owner: 'u1', lang: 'hi');
      expect(calls.last.method, 'install');
      expect(calls.last.arguments, {
        'owner': 'u1',
        'token': token.token,
        'expiresAt': token.expiresAt.millisecondsSinceEpoch,
      });
      expect(
        needsAskToken(
          now.millisecondsSinceEpoch,
          now.add(const Duration(hours: 1)).millisecondsSinceEpoch,
          now,
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'switching language in Me re-prepares the quick reply box in the new language',
    (tester) async {
      mockChannel((_) => null);
      final api = await pumpApp(
        tester,
        prefs: {'rashi': 4},
        overrides: [
          quickAskChannelProvider.overrideWithValue(quickAskChannel),
          pushServiceProvider.overrideWithValue(FakePush()),
        ],
      );
      await tester.tap(find.byKey(const ValueKey('tab-4')));
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('lang-hi'));
      expect(api.log, contains('update:lang=hi'));
      final langs = calls
          .where((c) => c.method == 'prepare')
          .map((c) => (c.arguments as Map)['lang']);
      expect(langs, contains('hi'));
    },
  );

  test(
    'denied permission skips minting, and clearing discards an in-flight token',
    () async {
      var allowed = false;
      mockChannel(
        (call) => call.method == 'prepare' && allowed ? <String, int>{} : null,
      );
      final started = Completer<void>();
      final pending = Completer<AskToken>();
      final sync = QuickAskSync(quickAskChannel, () {
        started.complete();
        return pending.future;
      }, now: () => now);
      await sync.sync(owner: 'u1', lang: 'en');
      expect(started.isCompleted, isFalse);

      allowed = true;
      final enabling = sync.sync(owner: 'u1', lang: 'en');
      await started.future;
      await sync.sync(owner: null, lang: 'en');
      pending.complete(token);
      await enabling;
      expect(calls.map((c) => c.method), ['prepare', 'prepare', 'clear']);
    },
  );

  testWidgets('a cold native Premium tap opens the paywall once', (
    tester,
  ) async {
    var action = 'premium';
    mockChannel((call) {
      if (call.method != 'takeAction') return null;
      final value = action;
      action = '';
      return value.isEmpty ? null : value;
    });
    await pumpApp(
      tester,
      prefs: {'rashi': 4},
      overrides: [quickAskChannelProvider.overrideWithValue(quickAskChannel)],
    );
    expect(find.byKey(const ValueKey('paywall-close')), findsOneWidget);
    expect(calls.where((c) => c.method == 'takeAction'), hasLength(1));
    expect(analyticsLog.events, contains('paywall_view {source: quick_ask_notification}'));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('drains worker counts once through consented Dart analytics', (tester) async {
    var counts = {'sent': 2, 'limit': 1};
    mockChannel((call) {
      if (call.method != 'takeAnalytics') return null;
      expect(call.arguments, {'owner': 'u1'});
      final drained = counts;
      counts = {};
      return drained;
    });
    await pumpApp(
      tester,
      overrides: [quickAskChannelProvider.overrideWithValue(quickAskChannel)],
    );
    final sent = analyticsLog.events.where((e) => e == 'ask_message_sent {source: notification}');
    final limit = analyticsLog.events.where((e) => e == 'ask_limit_reached {source: notification}');
    expect(sent, hasLength(2));
    expect(limit, hasLength(1));

    resumeApp(tester);
    await tester.pumpAndSettle();
    expect(sent, hasLength(2));
    expect(limit, hasLength(1));

    await appContainer(tester).read(quickAskEnabledProvider.notifier).set(false);
    await tester.pumpAndSettle();
    expect(analyticsLog.events, contains('quick_ask_toggled {on: 0}'));
    expect(analyticsLog.props['quick_ask'], 'off');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'resume reloads an opened Ask tab and sign-out clears native state',
    (tester) async {
      mockChannel((_) => null);
      final api = _ChatApi();
      await pumpApp(
        tester,
        api: api,
        prefs: {'rashi': 4},
        overrides: [quickAskChannelProvider.overrideWithValue(quickAskChannel)],
      );
      expect(api.loads, 0);
      await tester.tap(find.byKey(const ValueKey('tab-2')));
      await tester.pumpAndSettle();
      expect(api.loads, 1);

      resumeApp(tester);
      await tester.pumpAndSettle();
      expect(find.text('Answer from the notification'), findsOneWidget);

      final container = appContainer(tester);
      await container.read(authProvider.notifier).signOut();
      await tester.pumpAndSettle();
      expect(calls.last.method, 'clear');
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'reopening and buying Premium both tell Android to clear the cap',
    (tester) async {
      mockChannel((_) => null);
      final api = FakeApi()..sub = Subscription.free;
      await pumpApp(
        tester,
        api: api,
        prefs: {'rashi': 4},
        overrides: [quickAskChannelProvider.overrideWithValue(quickAskChannel)],
      );
      final container = appContainer(tester);
      expect(container.read(isPremiumProvider), isFalse);
      calls.clear();

      resumeApp(tester);
      await tester.pumpAndSettle();
      final reopen = calls.singleWhere((c) => c.method == 'prepare');
      expect(reopen.arguments, containsPair('reopen', true));
      expect(reopen.arguments, containsPair('clearCap', true));
      calls.clear();

      final bought = await container.read(subscriptionProvider.notifier).buy(
            api.plansResult.plans.first,
            FakeStore(),
            trial: false,
            provider: 'fake',
            confirm: () async => true,
          );
      expect(bought, BuyResult.bought);
      await tester.pumpAndSettle();
      final purchase = calls.singleWhere((c) => c.method == 'prepare');
      expect(purchase.arguments, containsPair('reopen', false));
      expect(purchase.arguments, containsPair('clearCap', true));
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('an offline resume leaves the open chat visible throughout', (
    tester,
  ) async {
    mockChannel((_) => null);
    final api = _ChatApi()
      ..chatSaved = [
        const ChatMessage(role: 'assistant', text: 'Existing answer'),
      ];
    await pumpApp(
      tester,
      api: api,
      prefs: {'rashi': 4},
      overrides: [quickAskChannelProvider.overrideWithValue(quickAskChannel)],
    );
    await tester.tap(find.byKey(const ValueKey('tab-2')));
    await tester.pumpAndSettle();
    final before = appContainer(tester).read(askProvider);

    final fetch = Completer<ChatHistory>();
    api.nextReload = fetch.future;
    resumeApp(tester);
    await tester.pump();
    expect(api.loads, 2);
    expect(find.text('Existing answer'), findsOneWidget);
    expect(find.byKey(const ValueKey('ask-loading')), findsNothing);

    fetch.completeError(ApiException('network'));
    await tester.pumpAndSettle();
    expect(appContainer(tester).read(askProvider), same(before));
    expect(find.text('Existing answer'), findsOneWidget);
    expect(find.byKey(const ValueKey('ask-load-failed')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'a resume fetch cannot overwrite a send that completed during it',
    (tester) async {
      mockChannel((_) => null);
      final api = _ChatApi();
      await pumpApp(
        tester,
        api: api,
        prefs: {'rashi': 4},
        overrides: [quickAskChannelProvider.overrideWithValue(quickAskChannel)],
      );
      await tester.tap(find.byKey(const ValueKey('tab-2')));
      await tester.pumpAndSettle();

      final fetch = Completer<ChatHistory>();
      api.nextReload = fetch.future;
      resumeApp(tester);
      await tester.pump();
      expect(api.loads, 2);
      await tester.enterText(
        find.byKey(const ValueKey('ask-input')),
        'Hello guide',
      );
      await tester.tap(find.byKey(const ValueKey('ask-send')));
      await tester.pumpAndSettle();
      expect(find.text('A calm answer to: Hello guide'), findsOneWidget);

      fetch.complete(const ChatHistory(id: 'c1', messages: []));
      await tester.pumpAndSettle();
      expect(find.text('A calm answer to: Hello guide'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
