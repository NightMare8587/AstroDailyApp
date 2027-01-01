import 'package:astrodaily/core/api/api_client.dart';
import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/api/chat.dart';
import 'package:astrodaily/core/push/dhruv_push.dart';
import 'package:astrodaily/core/push/push_service.dart';
import 'package:astrodaily/core/state/ask.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:astrodaily/features/ask/open_dhruv.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const _welcome = DhruvWelcome(
  conversationId: 'dhruv-thread',
  message: 'Hi! I’m Dhruv, your AI astrologer. Your Moon is in Taurus.',
  chips: [
    'What does my Moon mean?',
    'What is my birth star?',
    'What stands out today?',
  ],
  // The app should also greet people whose conversation was created by a reminder.
  created: false,
);

const _notification = <String, String>{
  'dhruv': '1',
  'click_action': 'dhruv',
  'conversation_id': 'dhruv-thread',
  'title': 'Dhruv',
  'body': 'I have a note about this week.',
  'type': 'week',
};

class _DhruvApi extends FakeApi {
  _DhruvApi() {
    chatSaved = [ChatMessage(role: 'assistant', text: _welcome.message)];
  }

  final welcomeLanguages = <String>[];
  final detailRequests = <String>[];
  final destinations = <String>[];
  int? welcomeStatus;
  ChatHistory? previous;

  @override
  Future<DhruvWelcome> dhruvWelcome({required String lang}) async {
    welcomeLanguages.add(lang);
    if (welcomeStatus case final status?) {
      throw ApiException('status', status: status);
    }
    return _welcome;
  }

  @override
  Future<ChatHistory?> previousChatHistory() async => previous;

  @override
  Future<ChatHistory> chatConversation(String id) async {
    detailRequests.add(id);
    if (id != _welcome.conversationId) {
      throw ApiException('status', status: 404);
    }
    return ChatHistory(id: id, messages: List.of(chatSaved), kind: 'dhruv');
  }

  @override
  Stream<ChatEvent> sendChat(
    String conversationId,
    String text, {
    required String lang,
    AskTopic? topic,
    ChatPhoto? photo,
  }) {
    destinations.add(conversationId);
    return super.sendChat(conversationId, text, lang: lang, topic: topic, photo: photo);
  }
}

void _usePhoneViewport(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(393, 873);
  tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetPadding);
}

void main() {
  const tab = ValueKey('tab-2');
  const unread = ValueKey('dhruv-unread');
  const typing = ValueKey('dhruv-welcome-typing');

  testWidgets(
    'refreshes an existing notification registration without asking again',
    (tester) async {
      final push = FakePush();
      final api = await pumpApp(
        tester,
        prefs: {'rashi': 4, 'push_prompted': true},
        overrides: [pushServiceProvider.overrideWithValue(push)],
      );
      expect(api.registeredTokens, contains(FakePush.token));
      expect(push.asked, 0);
    },
  );

  testWidgets(
    'warms up in the account language and reveals the welcome once with three sendable chips',
    (tester) async {
      _usePhoneViewport(tester);
      final api = _DhruvApi()
        ..previous = const ChatHistory(
          id: 'legacy',
          messages: [
            ChatMessage(role: 'user', text: 'An earlier question'),
            ChatMessage(role: 'assistant', text: 'Your previous Ask reply.'),
          ],
        );
      await pumpApp(tester, api: api, prefs: {'rashi': 4, 'lang': 'hi'});
      expect(api.welcomeLanguages, ['hi']);
      expect(find.byKey(unread), findsOneWidget);
      expect(analyticsLog.events, isNot(contains('dhruv_welcome_seen')));

      await tester.tap(find.byKey(tab));
      await tester.pump();
      final header = find.byKey(const ValueKey('dhruv-header'));
      final title = find.descendant(of: header, matching: find.text('ध्रुव'));
      final subtitle = find.text('AI ज्योतिषी');
      expect(
        tester.getRect(subtitle).top,
        greaterThanOrEqualTo(tester.getRect(title).bottom),
      );
      expect(find.byKey(typing), findsOneWidget);
      expect(find.text(_welcome.message), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text(_welcome.message), findsOneWidget);
      final earlierReply = find.text('Your previous Ask reply.');
      final divider = find.text('ध्रुव से बातचीत');
      expect(
        tester.getRect(earlierReply).bottom,
        lessThan(tester.getRect(divider).top),
      );
      expect(
        tester.getRect(divider).bottom,
        lessThan(tester.getRect(find.text(_welcome.message)).top),
      );
      final suggestions = find.byKey(const ValueKey('dhruv-suggestions'));
      final input = find.byKey(const ValueKey('ask-input'));
      final chipTop = tester
          .getTopLeft(find.byKey(const ValueKey('dhruv-chip-0')))
          .dy;
      for (var index = 0; index < 3; index++) {
        final chip = find.byKey(ValueKey('dhruv-chip-$index'));
        expect(
          find.descendant(of: suggestions, matching: chip),
          findsOneWidget,
        );
        expect(tester.getTopLeft(chip).dy, chipTop);
      }
      expect(
        tester.getRect(suggestions).bottom,
        lessThanOrEqualTo(tester.getRect(input).top),
      );
      expect(tester.takeException(), isNull);
      final lastChip = find.byKey(const ValueKey('dhruv-chip-2'));
      final horizontal = Scrollable.of(tester.element(lastChip)).position;
      expect(horizontal.axis, Axis.horizontal);
      await tester.drag(suggestions, const Offset(-280, 0));
      await tester.pumpAndSettle();
      expect(horizontal.pixels, greaterThan(0));
      await tester.ensureVisible(lastChip);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(suggestions).contains(tester.getCenter(lastChip)),
        isTrue,
      );
      await tapKey(tester, const ValueKey('dhruv-chip-1'));
      expect(suggestions, findsNothing);
      expect(api.destinations, ['dhruv-thread']);
      expect(api.chatSent, [_welcome.chips[1]]);
      expect(
        analyticsLog.events,
        containsAllInOrder(['dhruv_welcome_seen', 'dhruv_chip_tap {index: 1}']),
      );
      expect(
        ProviderScope.containerOf(tester.element(find.byType(Scaffold).first))
            .read(sharedPreferencesProvider)
            .getBool('dhruv_welcome_seen:${readyUser.id}'),
        isTrue,
      );
      await tapKey(tester, const ValueKey('tab-0'));
      expect(find.byKey(unread), findsNothing);
      await tapKey(tester, tab);
      expect(find.byKey(typing), findsNothing);
      expect(api.welcomeLanguages, hasLength(1));
    },
  );

  testWidgets(
    'an already seen welcome is shown as history on a fresh app session',
    (tester) async {
      await pumpApp(
        tester,
        api: _DhruvApi(),
        prefs: {'rashi': 4, 'dhruv_welcome_seen:${readyUser.id}': true},
      );
      expect(find.byKey(unread), findsNothing);
      await tapKey(tester, tab);
      expect(find.text(_welcome.message), findsOneWidget);
      expect(find.byKey(typing), findsNothing);
      expect(analyticsLog.events, isNot(contains('dhruv_welcome_seen')));
    },
  );

  testWidgets('409 offers to add birth details without showing a welcome dot', (
    tester,
  ) async {
    await pumpApp(
      tester,
      api: _DhruvApi()..welcomeStatus = 409,
      prefs: {'rashi': 4},
    );
    expect(find.byKey(unread), findsNothing);
    await tapKey(tester, tab);
    expect(find.byKey(const ValueKey('dhruv-add-birth')), findsOneWidget);
    expect(find.byKey(const ValueKey('ask-input')), findsNothing);
  });

  testWidgets(
    'foreground Dhruv data refreshes history and a notification tap opens that thread',
    (tester) async {
      final api = _DhruvApi();
      final pushService = FakePush();
      Map<String, String>? pending;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(dhruvPushChannel, (call) async {
        expect(call.method, 'takeAction');
        final action = pending;
        pending = null;
        return action;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(dhruvPushChannel, null),
      );

      await pumpApp(
        tester,
        api: api,
        prefs: {'rashi': 4},
        overrides: [
          pushServiceProvider.overrideWithValue(pushService),
          dhruvPushChannelProvider.overrideWithValue(dhruvPushChannel),
        ],
      );
      api.chatSaved.add(
        ChatMessage(role: 'assistant', text: _notification['body']!),
      );
      final parsed = parseDhruvPush(_notification)!;
      pushService.arrived.add(
        ForegroundPush(title: 'Dhruv', body: parsed.body, dhruv: parsed),
      );
      await tester.pumpAndSettle();
      expect(api.detailRequests, ['dhruv-thread', 'dhruv-thread']);
      expect(find.byKey(const ValueKey('toast-push')), findsNothing);

      pending = _notification;
      await messenger.handlePlatformMessage(
        dhruvPushChannel.name,
        dhruvPushChannel.codec.encodeMethodCall(
          const MethodCall('actionAvailable'),
        ),
        (_) {},
      );
      await tester.pumpAndSettle();
      expect(find.text('AI astrologer'), findsOneWidget);
      expect(find.text(parsed.body), findsOneWidget);
      expect(analyticsLog.events, contains('dhruv_message_open {type: week}'));
      expect(analyticsLog.events.join(' '), isNot(contains(parsed.body)));
      expect(api.detailRequests.last, 'dhruv-thread');
    },
  );

  testWidgets(
    'a cold-start notification is consumed and its specific message is visible',
    (tester) async {
      final api = _DhruvApi()
        ..chatSaved.add(
          ChatMessage(role: 'assistant', text: _notification['body']!),
        )
        ..chatSaved.addAll(
          List.generate(
            24,
            (i) => ChatMessage(role: 'assistant', text: 'Later message $i'),
          ),
        );
      Map<String, String>? pending = _notification;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(dhruvPushChannel, (call) async {
        final action = pending;
        pending = null;
        return action;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(dhruvPushChannel, null),
      );
      await pumpApp(
        tester,
        api: api,
        prefs: {'rashi': 4},
        overrides: [
          dhruvPushChannelProvider.overrideWithValue(dhruvPushChannel),
        ],
      );
      expect(find.text(_notification['body']!).hitTestable(), findsOneWidget);
      expect(
        analyticsLog.events.where(
          (event) => event.startsWith('dhruv_message_open'),
        ),
        ['dhruv_message_open {type: week}'],
      );
    },
  );

  testWidgets(
    'the final free reply replaces the composer with the Premium bar at phone size',
    (tester) async {
      _usePhoneViewport(tester);
      final api = _DhruvApi()
        ..chatLeft = 0
        ..sub = const Subscription(premium: false);
      await pumpApp(tester, api: api, prefs: {'rashi': 4});
      await tapKey(tester, tab);
      await tapKey(tester, const ValueKey('dhruv-chip-0'));
      final card = find.byKey(const ValueKey('dhruv-premium-card'));
      expect(card, findsOneWidget);
      expect(tester.getSize(card).height, lessThanOrEqualTo(50));
      expect(tester.widget<Text>(find.text('More questions a day')).maxLines, 1);
      expect(find.byKey(const ValueKey('ask-input')), findsNothing);
      expect(find.byKey(const ValueKey('ask-send')), findsNothing);
      expect(find.byKey(const ValueKey('dhruv-suggestions')), findsNothing);
      expect(
        find.text("Let's continue a bit later").hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      expect(
        find.descendant(
          of: card,
          matching: find.text("Let's continue a bit later"),
        ),
        findsNothing,
      );
      await tapKey(tester, const ValueKey('ask-premium'));
      expect(analyticsLog.events, contains('paywall_view {source: ask_limit}'));
    },
  );

  testWidgets(
    'the composer grows with a draft and hides welcome chips even after a failed send',
    (tester) async {
      _usePhoneViewport(tester);
      final api = _DhruvApi()..chatSendStatus = 503;
      await pumpApp(tester, api: api, prefs: {'rashi': 4});
      await tapKey(tester, tab);
      final input = find.byKey(const ValueKey('ask-input'));
      final initialHeight = tester.getSize(input).height;
      const draft = 'First line\nSecond line';
      await tester.enterText(input, draft);
      await tester.pumpAndSettle();
      expect(tester.getSize(input).height, greaterThan(initialHeight));
      await tapKey(tester, const ValueKey('ask-send'));
      expect(find.byKey(const ValueKey('dhruv-suggestions')), findsNothing);
      expect(tester.widget<TextField>(input).controller?.text, draft);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('screen questions use their own allowance in the Dhruv thread', (
    tester,
  ) async {
    final api = _DhruvApi()
      ..chatLeft = 0
      ..sub = const Subscription(premium: false);
    await pumpApp(tester, api: api, prefs: {'rashi': 4});
    await tapKey(tester, tab);
    await tapKey(tester, const ValueKey('dhruv-chip-0'));
    final input = find.byKey(const ValueKey('ask-input'));
    final topicTag = find.byKey(const ValueKey('ask-topic-chip'));
    expect(input, findsNothing);

    const topic = AskTopic(
      source: 'today',
      label: 'Today’s timing',
      note: 'A good window at noon',
      starters: ['What makes noon a good time?'],
    );
    openDhruvTopic(tester.element(find.byKey(tab)), topic);
    await tester.pumpAndSettle();
    expect(topicTag, findsOneWidget);
    expect(input, findsOneWidget);
    expect(find.byKey(const ValueKey('ask-premium')), findsNothing);
    await sendTopicStarter(tester, api);
    expect(api.destinations, ['dhruv-thread', 'dhruv-thread']);
    expect(find.text('2 free questions left today'), findsOneWidget);

    api.chatTopicSendStatus = 429;
    api.chatTopicSendReason = 'daily_limit';
    await tester.enterText(input, 'And after noon?');
    await tapKey(tester, const ValueKey('ask-send'));
    expect(find.byKey(const ValueKey('ask-problem')), findsOneWidget);
    expect(api.chatRequests.last.topic, same(topic));

    await tapKey(tester, const ValueKey('tab-0'));
    await tapKey(tester, tab);
    expect(topicTag, findsNothing);
    expect(input, findsNothing);
    expect(find.text("Let's continue a bit later"), findsOneWidget);
    expect(find.byKey(const ValueKey('ask-premium')), findsOneWidget);
  });

  testWidgets(
    'a final reply saves the reset time per account and unlocks after reopening',
    (tester) async {
      _usePhoneViewport(tester);
      var now = DateTime(2026, 12, 25, 18, 39);
      final api = _DhruvApi()
        ..sub = const Subscription(premium: false)
        ..chatLeft = 0
        ..chatRetryAfterSeconds = 60;
      final clock = askClockProvider.overrideWithValue(() => now);
      final input = find.byKey(const ValueKey('ask-input'));
      final prefsKey = 'dhruv_reply_reset:${readyUser.id}:main';
      const line = "Let's continue after 6:40 pm";

      await pumpApp(tester, api: api, prefs: {'rashi': 4}, overrides: [clock]);
      await tapKey(tester, tab);
      await tapKey(tester, const ValueKey('dhruv-chip-0'));
      expect(find.text(line).hitTestable(), findsOneWidget);
      expect(find.text('Questions after 6:40 pm'), findsOneWidget);
      expect(input, findsNothing);
      final prefs = ProviderScope.containerOf(
        tester.element(find.byKey(tab)),
      ).read(sharedPreferencesProvider);
      final reset = now.add(const Duration(minutes: 1)).millisecondsSinceEpoch;
      expect(prefs.getInt(prefsKey), reset);
      await tester.pumpWidget(const SizedBox());

      await pumpApp(
        tester,
        api: api,
        prefs: {
          'rashi': 4,
          'dhruv_welcome_seen:${readyUser.id}': true,
          'dhruv_reply_reset:another-account:main': reset + 3600000,
          prefsKey: reset,
        },
        overrides: [clock],
      );
      await tapKey(tester, tab);
      expect(find.text(line), findsOneWidget);
      expect(input, findsNothing);

      now = now.add(const Duration(minutes: 1));
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
      expect(input, findsOneWidget);
      expect(find.text(line), findsNothing);
      final reopened = ProviderScope.containerOf(
        tester.element(input),
      ).read(sharedPreferencesProvider);
      expect(reopened.getInt(prefsKey), isNull);
      expect(
        reopened.getInt('dhruv_reply_reset:another-account:main'),
        reset + 3600000,
      );
    },
  );

  testWidgets(
    'a Hindi topic limit displays the next day and does not block the main composer',
    (tester) async {
      final now = DateTime(2026, 12, 25, 23, 15);
      final api = _DhruvApi()
        ..sub = const Subscription(premium: false)
        ..chatTopicSendStatus = 429
        ..chatTopicSendReason = 'daily_limit'
        ..chatTopicRetryAfterSeconds = 10 * 3600;
      await pumpApp(
        tester,
        api: api,
        prefs: {'rashi': 4, 'lang': 'hi'},
        overrides: [askClockProvider.overrideWithValue(() => now)],
      );
      const topic = AskTopic(
        source: 'today',
        label: 'आज',
        starters: ['आज क्या करूँ?'],
      );
      openDhruvTopic(tester.element(find.byKey(tab)), topic);
      await tester.pumpAndSettle();
      final input = find.byKey(const ValueKey('ask-input'));
      await tester.enterText(input, 'आज क्या करूँ?');
      await tapKey(tester, const ValueKey('ask-send'));
      expect(find.textContaining(RegExp(r'कल 9:15')), findsNWidgets(2));
      expect(find.textContaining('pm'), findsNothing);
      expect(input, findsNothing);
      await tapKey(tester, const ValueKey('ask-topic-dismiss'));
      expect(input, findsOneWidget);
      expect(find.byKey(const ValueKey('ask-premium')), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'long-pressing an assistant reply opens an in-app report sheet without opening email',
    (tester) async {
      final desk = FakeHelpDesk();
      final api = _DhruvApi();
      await pumpApp(
        tester,
        api: api,
        prefs: {'rashi': 4},
        overrides: [helpDeskProvider.overrideWithValue(desk)],
      );
      await tapKey(tester, tab);
      final gesture = await tester.startGesture(
        tester.getTopLeft(find.text(_welcome.message)) + const Offset(14, 8),
      );
      await tester.pump(const Duration(milliseconds: 650));
      await gesture.up();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Report'));
      await tester.pumpAndSettle();

      expect(desk.subject, isNull);
      expect(find.byKey(const ValueKey('dhruv-report-sheet')), findsOneWidget);
      final send = find.byKey(const ValueKey('dhruv-report-send'));
      expect(tester.widget<FilledButton>(send).onPressed, isNull);

      await tester.tap(find.byKey(const ValueKey('dhruv-report-reason-inaccurate')));
      await tester.pump();
      await tester.enterText(
        find.byKey(const ValueKey('dhruv-report-note')),
        'Date was off',
      );
      await tester.pump();
      await tester.tap(send);
      await tester.pumpAndSettle();

      expect(desk.subject, isNull);
      expect(find.byKey(const ValueKey('dhruv-report-sheet')), findsNothing);
      expect(find.byKey(const ValueKey('dhruv-report-thanks')), findsOneWidget);
      expect(api.chatReports, [
        {
          'reason': 'inaccurate',
          'messageText': _welcome.message,
          'note': 'Date was off',
          'conversationId': _welcome.conversationId,
        },
      ]);
    },
  );

  testWidgets(
    'report sheet shows Hindi copy and keeps the draft if sending fails',
    (tester) async {
      final api = _DhruvApi()..reportStatus = 500;
      await pumpApp(
        tester,
        api: api,
        prefs: {'rashi': 4, 'lang': 'hi'},
      );
      await tapKey(tester, tab);
      final gesture = await tester.startGesture(
        tester.getTopLeft(find.text(_welcome.message)) + const Offset(14, 8),
      );
      await tester.pump(const Duration(milliseconds: 650));
      await gesture.up();
      await tester.pumpAndSettle();
      await tester.tap(find.text('रिपोर्ट करें'));
      await tester.pumpAndSettle();

      expect(find.text('इस जवाब की रिपोर्ट करें'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('dhruv-report-reason-other')));
      await tester.enterText(
        find.byKey(const ValueKey('dhruv-report-note')),
        'सही नहीं है',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('dhruv-report-send')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('dhruv-report-error')), findsOneWidget);
      expect(find.text('सही नहीं है'), findsOneWidget);

      api.reportStatus = null;
      await tester.tap(find.byKey(const ValueKey('dhruv-report-send')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('dhruv-report-sheet')), findsNothing);
      expect(api.chatReports.single['reason'], 'other');
    },
  );
}
