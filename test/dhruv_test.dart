import 'package:astrodaily/core/api/api_client.dart';
import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/api/chat.dart';
import 'package:astrodaily/core/push/dhruv_push.dart';
import 'package:astrodaily/core/push/push_service.dart';
import 'package:astrodaily/core/state/providers.dart';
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
  }) {
    destinations.add(conversationId);
    return super.sendChat(conversationId, text, lang: lang);
  }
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
      final api = _DhruvApi()
        ..previous = const ChatHistory(
          id: 'legacy',
          messages: [
            ChatMessage(role: 'assistant', text: 'Your previous Ask reply.'),
          ],
        );
      await pumpApp(tester, api: api, prefs: {'rashi': 4, 'lang': 'hi'});
      expect(api.welcomeLanguages, ['hi']);
      expect(find.byKey(unread), findsOneWidget);
      expect(analyticsLog.events, isNot(contains('dhruv_welcome_seen')));

      await tester.tap(find.byKey(tab));
      await tester.pump();
      expect(find.text('ध्रुव · AI ज्योतिषी'), findsOneWidget);
      expect(find.byKey(typing), findsOneWidget);
      expect(find.text(_welcome.message), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text(_welcome.message), findsOneWidget);
      expect(find.text('Your previous Ask reply.'), findsOneWidget);
      for (var index = 0; index < 3; index++) {
        expect(find.byKey(ValueKey('dhruv-chip-$index')), findsOneWidget);
      }
      await tapKey(tester, const ValueKey('dhruv-chip-1'));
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
      expect(find.text('Dhruv · AI astrologer'), findsOneWidget);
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
    'the final free reply adds Dhruv’s sign-off and a separate Premium card',
    (tester) async {
      final api = _DhruvApi()
        ..chatLeft = 0
        ..sub = const Subscription(premium: false);
      await pumpApp(tester, api: api, prefs: {'rashi': 4});
      await tapKey(tester, tab);
      await tapKey(tester, const ValueKey('dhruv-chip-0'));
      final card = find.byKey(const ValueKey('dhruv-premium-card'));
      expect(card, findsOneWidget);
      expect(find.text("Let's continue tomorrow"), findsOneWidget);
      expect(
        find.descendant(
          of: card,
          matching: find.text("Let's continue tomorrow"),
        ),
        findsNothing,
      );
      await tapKey(tester, const ValueKey('ask-premium'));
      expect(analyticsLog.events, contains('paywall_view {source: ask_limit}'));
    },
  );

  testWidgets(
    'long-pressing an assistant reply opens a support draft only on Report',
    (tester) async {
      final desk = FakeHelpDesk();
      await pumpApp(
        tester,
        api: _DhruvApi(),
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
      expect(desk.subject, isNull);
      await tester.tap(find.text('Report'));
      await tester.pumpAndSettle();
      expect(desk.subject, 'Report a Dhruv reply');
      expect(desk.body, _welcome.message);
    },
  );
}
