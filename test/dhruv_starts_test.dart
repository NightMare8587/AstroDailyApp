import 'dart:async';

import 'package:astrodaily/core/api/api_client.dart';
import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/api/chat.dart';
import 'package:astrodaily/core/api/followups.dart';
import 'package:astrodaily/core/api/inbox.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/push/dhruv_push.dart';
import 'package:astrodaily/core/push/push_service.dart';
import 'package:astrodaily/core/state/ask.dart';
import 'package:astrodaily/core/state/auth.dart';
import 'package:astrodaily/core/state/dhruv_frequency.dart';
import 'package:astrodaily/core/state/dhruv_seen.dart';
import 'package:astrodaily/core/state/followups.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:astrodaily/core/theme/tokens.dart';
import 'package:astrodaily/features/ask/followups_page.dart';
import 'package:astrodaily/features/ask/open_dhruv.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const tab = ValueKey('tab-2');
const interview = DhruvFollowup(id: 'f1', label: 'job interview', date: '2027-01-01');
const exam = DhruvFollowup(id: 'f2', label: 'maths exam', date: '2027-02-03');
const topic = AskTopic(source: 'today', label: 'Today', starters: ['Why noon?']);
Finder k(String key) => find.byKey(ValueKey(key));

ChatMessage reminder({int hoursAgo = 1, String text = 'How is work going?', List<String> chips = const ['Going well', 'Slow', 'Tell me more']}) =>
    ChatMessage(role: 'assistant', text: text, source: 'reminder', chips: chips, createdAt: DateTime.now().toUtc().subtract(Duration(hours: hoursAgo)));

class _Api extends FakeApi {
  _Api({List<ChatMessage>? messages, List<DhruvFollowup>? followups}) {
    chatSaved = messages ?? [const ChatMessage(role: 'assistant', text: 'Hello')];
    followupItems = followups;
  }

  DhruvFollowup? nextOffer; // comes with the next reply
  int? answerStatus; // accept and delete fail with it; 0 is no network
  Completer<void>? holdAnswer;
  final answers = <String>[];

  @override
  Future<ChatHistory> chatConversation(String id) async => ChatHistory(id: 'c1', kind: 'dhruv', messages: List.of(chatSaved));

  @override
  Stream<ChatEvent> sendChat(String conversationId, String text, {required String lang, AskTopic? topic, ChatPhoto? photo}) async* {
    await for (final e in super.sendChat(conversationId, text, lang: lang, topic: topic, photo: photo)) {
      if (e is ChatDone && nextOffer != null) {
        final offer = nextOffer!;
        followupItems = [...?followupItems?.where((f) => f.id != offer.id), offer];
        nextOffer = null;
        yield ChatDone(e.remaining, followup: offer);
      } else {
        yield e;
      }
    }
  }

  Future<void> _answer(String what) async {
    answers.add(what);
    if (holdAnswer != null) await holdAnswer!.future;
    if (answerStatus case final s?) throw ApiException('status', status: s == 0 ? null : s);
  }

  @override
  Future<void> acceptFollowup(String id) async {
    await _answer('yes $id');
    followupItems = [for (final f in followupItems!) f.id == id ? f.accept() : f];
  }

  @override
  Future<void> deleteFollowup(String id) async {
    await _answer('delete $id');
    followupItems = [for (final f in followupItems!) if (f.id != id) f];
  }
}

ProviderContainer container(WidgetTester tester) => ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

void small(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 640);
  tester.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<void> openChat(WidgetTester tester, FakeApi api, {String lang = 'en', Map<String, Object> prefs = const {}}) async {
  await pumpApp(tester, api: api, prefs: {'rashi': 4, 'lang': lang, ...prefs});
  await tapKey(tester, tab);
}

Iterable<String> logged(String start) => analyticsLog.events.where((e) => e.startsWith(start));

void main() {
  group('reply chips', () {
    testWidgets('one tap sends the exact text once, and they go away', (tester) async {
      final api = _Api(messages: [reminder(text: 'Older', chips: ['Old chip']), reminder()]);
      await openChat(tester, api);
      expect(find.text('Old chip'), findsNothing);
      api.holdChat = Completer();
      await tester.enterText(k('ask-input'), 'a draft');
      await tester.tap(k('reply-chip-1'));
      await tester.tap(k('reply-chip-1'));
      await tester.tap(k('reply-chip-0'));
      await tester.pump();
      expect(k('reply-chip-0'), findsNothing);
      api.holdChat!.complete();
      await tester.pumpAndSettle();
      expect(api.chatSent, ['Slow']);
      expect(api.chatRequests.single.topic, isNull);
      expect(k('reply-chip-0'), findsNothing);
      expect(find.text('a draft'), findsOneWidget);
      expect(logged('dhruv_reply_chip_tap'), ['dhruv_reply_chip_tap']);
    });

    testWidgets('typing an answer also removes them; a failed send brings them back', (tester) async {
      final api = _Api(messages: [reminder()])..chatSendStatus = 503;
      await openChat(tester, api);
      await tapKey(tester, const ValueKey('reply-chip-0'));
      expect(k('reply-chip-0'), findsOneWidget);
      expect(k('ask-problem'), findsOneWidget);
      api.chatSendStatus = null;
      await tester.enterText(k('ask-input'), 'My own words');
      await tapKey(tester, const ValueKey('ask-send'));
      expect(api.chatSent, ['My own words']);
      expect(k('reply-chip-0'), findsNothing);
    });

    testWidgets('with a screen attached the answer still goes without a topic', (tester) async {
      final api = _Api(messages: [reminder()]);
      await openChat(tester, api);
      openDhruvTopic(tester.element(find.byKey(tab)), topic);
      await tester.pumpAndSettle();
      expect(k('ask-topic-chip'), findsOneWidget);
      await tapKey(tester, const ValueKey('reply-chip-0'));
      expect(api.chatRequests.single.topic, isNull);
      expect(k('ask-topic-chip'), findsNothing);
    });

    for (final lang in ['en', 'hi']) {
      testWidgets('small screen, large text, $lang: chips and offer wrap and stay easy to tap', (tester) async {
        final chips = lang == 'hi' ? ['मन शांत करने की बात', 'आज के दिन की बात', 'हाँ'] : ['Something calming for the night', 'My day', 'No'];
        final api = _Api(messages: [reminder(chips: chips)], followups: [interview])..frequency = DhruvFrequency.daily;
        // The Today and Me pages overflow at this size without any of this; only what is new is checked here.
        final report = FlutterError.onError;
        FlutterError.onError = (d) => '$d'.contains(RegExp('/features/(today/|me/me_screen)')) ? null : report!(d);
        addTearDown(() => FlutterError.onError = report);
        await openChat(tester, api, lang: lang);
        small(tester);
        await tester.pumpAndSettle();
        for (final key in ['reply-chip-0', 'reply-chip-1', 'reply-chip-2', 'offer-yes-f1', 'offer-no-f1']) {
          if (key == 'offer-yes-f1') {
            expect(k('chat-offer-f1'), findsNothing); // it waits for the chips
            await tapKey(tester, const ValueKey('reply-chip-2'));
          }
          await tester.scrollUntilVisible(k(key), 60, scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first);
          final r = tester.getRect(k(key));
          expect(r.height, greaterThanOrEqualTo(44), reason: key);
          expect(r.width, greaterThanOrEqualTo(44), reason: key);
          expect(r.right, lessThanOrEqualTo(320), reason: key);
        }
        final title = find.text(lang == 'hi' ? 'बाद में पूछूँ कि कैसा रहा?' : 'Shall I ask how it went?');
        expect(title, findsOneWidget);
        expect(DefaultTextStyle.of(tester.element(title)).style.color!.computeLuminance(), greaterThan(.5)); // light words on the dark theme
        await tapKey(tester, const ValueKey('ask-followups'));
        expect(find.byType(FollowupsPage), findsOneWidget);
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await tester.pumpAndSettle();
        await tapKey(tester, const ValueKey('tab-4'));
        await tester.scrollUntilVisible(k('dhruv-often-off'), 200, scrollable: find.byType(Scrollable).hitTestable().first);
        expect(tester.getSize(k('dhruv-often-important')).height, greaterThanOrEqualTo(44));
        FlutterError.onError = report;
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('an open offer waits while the newest message has chips, and comes back after the answer', (tester) async {
    final api = _Api(messages: [reminder()], followups: [interview]);
    await openChat(tester, api);
    expect(k('reply-chip-0'), findsOneWidget);
    expect(k('chat-offer-f1'), findsNothing);
    expect(logged('dhruv_offer_shown'), isEmpty);
    await tapKey(tester, const ValueKey('reply-chip-0'));
    expect(k('chat-offer-f1'), findsOneWidget);
    expect(logged('dhruv_offer_shown'), hasLength(1));
  });

  testWidgets('a screen reader meets each chip once, as a button', (tester) async {
    final handle = tester.ensureSemantics();
    await openChat(tester, _Api(messages: [reminder()]));
    for (final chip in ['Going well', 'Slow', 'Tell me more']) {
      expect(find.semantics.byLabel(chip), findsOne);
      expect(find.semantics.byLabel(chip), isSemantics(label: chip, isButton: true, hasTapAction: true));
    }
    handle.dispose();
  });

  group('free reply', () {
    final resetKey = 'dhruv_reply_reset:${readyUser.id}:main';
    Map<String, Object> limited() => {resetKey: DateTime.now().add(const Duration(hours: 5)).millisecondsSinceEpoch};

    testWidgets('a remembered limit does not lock the answer to a fresh message, and the server still decides', (tester) async {
      final api = _Api(messages: [reminder()])
        ..sub = const Subscription(premium: false)
        ..chatLeft = 0
        ..chatRetryAfterSeconds = 3600;
      await openChat(tester, api, prefs: limited());
      expect(k('ask-input'), findsOneWidget);
      expect(k('dhruv-premium-card'), findsNothing);
      expect(k('ask-problem'), findsNothing);
      api.holdChat = Completer();
      await tester.tap(k('reply-chip-0'));
      await tester.pump();
      expect(k('dhruv-premium-card'), findsNothing); // not while the answer is on its way
      api.holdChat!.complete();
      await tester.pumpAndSettle();
      expect(api.chatSent, ['Going well']);
      expect(k('ask-input'), findsNothing); // nothing left, and the newest message is an ordinary one again
      expect(k('dhruv-premium-card'), findsOneWidget);

      api.chatSaved = [...api.chatSaved, reminder(text: 'A new one')];
      await container(tester).read(askProvider.notifier).reload();
      await tester.pumpAndSettle();
      expect(k('ask-input'), findsOneWidget);
      api
        ..chatSendStatus = 429
        ..chatSendReason = 'daily_limit';
      await tapKey(tester, const ValueKey('reply-chip-0'));
      expect(k('ask-input'), findsNothing);
      expect(k('reply-chip-0'), findsNothing);
      expect(k('ask-problem'), findsOneWidget);
      expect(k('dhruv-premium-card'), findsOneWidget);
    });

    for (final (name, message) in [
      ('older than 48 hours', reminder(hoursAgo: 49)),
      ('from an older server', const ChatMessage(role: 'assistant', text: 'Hello')),
    ]) {
      testWidgets('the limit stays for a message $name', (tester) async {
        await openChat(tester, _Api(messages: [message])..sub = const Subscription(premium: false), prefs: limited());
        expect(k('ask-input'), findsNothing);
        expect(k('reply-chip-0'), findsNothing);
        expect(k('dhruv-premium-card'), findsOneWidget);
      });
    }
  });

  group('offer card', () {
    testWidgets('comes with a reply; Yes is saved once and confirmed', (tester) async {
      final api = _Api(followups: [])..nextOffer = interview;
      await openChat(tester, api);
      expect(k('ask-followups'), findsNothing);
      await tester.enterText(k('ask-input'), 'I have an interview');
      await tapKey(tester, const ValueKey('ask-send'));
      expect(find.text('Shall I ask how it went?'), findsOneWidget);
      expect(find.text('job interview · 1 Jan'), findsOneWidget);
      api.holdAnswer = Completer();
      await tester.tap(k('offer-yes-f1'));
      await tester.tap(k('offer-yes-f1'));
      await tester.pump();
      await tester.tap(k('offer-no-f1'), warnIfMissed: false);
      api.holdAnswer!.complete();
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(api.answers, ['yes f1']);
      expect(k('chat-offer-f1'), findsNothing);
      expect(find.text('Okay, I will ask you how it went.'), findsOneWidget);
      expect(k('ask-followups'), findsOneWidget);
      expect(logged('dhruv_offer'), ['dhruv_offer_shown', 'dhruv_offer_yes']);
      expect(analyticsLog.events.join(), isNot(contains('interview')));
    });

    testWidgets('an open offer is there after reopening; No removes it for good', (tester) async {
      final api = _Api(followups: [interview]);
      await openChat(tester, api, lang: 'hi');
      expect(find.text('बाद में पूछूँ कि कैसा रहा?'), findsOneWidget);
      await tapKey(tester, const ValueKey('offer-no-f1'));
      expect(api.answers, ['delete f1']);
      expect(k('chat-offer-f1'), findsNothing);
      await tapKey(tester, const ValueKey('tab-0'));
      await tapKey(tester, tab);
      expect(k('chat-offer-f1'), findsNothing);
      expect(logged('dhruv_offer'), ['dhruv_offer_shown', 'dhruv_offer_no']);
    });

    testWidgets('a list asked for before the answer does not bring the offer back', (tester) async {
      final api = _SlowList();
      await openChat(tester, api);
      final hold = api.hold = Completer();
      unawaited(container(tester).read(followupsProvider.notifier).refresh());
      await tester.pump();
      await tapKey(tester, const ValueKey('offer-no-f1'));
      api.hold = null;
      hold.complete();
      await tester.pumpAndSettle();
      expect(k('chat-offer-f1'), findsNothing);
      expect(container(tester).read(followupsProvider).items, isEmpty);
    });

    testWidgets('gone on the server: the card just goes', (tester) async {
      final api = _Api(followups: [interview])..answerStatus = 404;
      await openChat(tester, api);
      await tapKey(tester, const ValueKey('offer-yes-f1'));
      expect(k('chat-offer-f1'), findsNothing);
      expect(k('offer-done'), findsNothing);
      expect(logged('dhruv_offer_yes'), isEmpty);
    });

    testWidgets('no network keeps the card for another try, and ten already links to the list', (tester) async {
      final api = _Api(followups: [exam.accept(), interview])..answerStatus = 0;
      await openChat(tester, api);
      await tapKey(tester, const ValueKey('offer-no-f1'));
      expect(find.text('That did not save. Please try again.'), findsOneWidget);
      api.answerStatus = 409;
      await tapKey(tester, const ValueKey('offer-yes-f1'));
      expect(find.textContaining('I already have 10 events'), findsOneWidget);
      await tapKey(tester, const ValueKey('offer-see-list'));
      expect(find.byType(FollowupsPage), findsOneWidget);
      api.answerStatus = null;
      await tapKey(tester, const ValueKey('followup-remove-f2'));
      await tapKey(tester, const ValueKey('followup-remove-yes'));
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('offer-yes-f1'));
      expect(api.followupItems!.single.accepted, isTrue);
      expect(k('chat-offer-f1'), findsNothing);
    });
  });

  group('list', () {
    testWidgets('from settings: offers with Yes and No, events with a confirm, then a plain empty page', (tester) async {
      final api = _Api(followups: [interview, exam.accept()]);
      await pumpApp(tester, api: api, prefs: {'rashi': 4});
      expect(api.followupLoads, 0); // nothing asked for at start
      await tapKey(tester, const ValueKey('tab-4'));
      await tapKey(tester, const ValueKey('me-followups'));
      expect(find.text('Waiting for your answer'), findsOneWidget);
      await tapKey(tester, const ValueKey('offer-yes-f1'));
      expect(find.text('Waiting for your answer'), findsNothing);
      expect(tester.getTopLeft(k('followup-f1')).dy, lessThan(tester.getTopLeft(k('followup-f2')).dy));

      await tapKey(tester, const ValueKey('followup-remove-f1'));
      await tapKey(tester, const ValueKey('followup-remove-no'));
      expect(api.answers, ['yes f1']);
      api.answerStatus = 0;
      await tapKey(tester, const ValueKey('followup-remove-f1'));
      await tapKey(tester, const ValueKey('followup-remove-yes'));
      expect(k('followup-f1'), findsOneWidget);
      expect(k('followup-remove-failed'), findsOneWidget);
      api.answerStatus = null;
      for (final id in ['f1', 'f2']) {
        await tapKey(tester, ValueKey('followup-remove-$id'));
        await tapKey(tester, const ValueKey('followup-remove-yes'));
      }
      expect(k('followups-empty'), findsOneWidget);
      expect(logged('dhruv_offer'), ['dhruv_offer_yes']); // removing an event is not a No
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(k('me-followups'), findsNothing);
    });

    for (final (name, items) in [('an older server', null), ('the feature off', <DhruvFollowup>[])]) {
      testWidgets('with $name there is no way in, and the chat works as before', (tester) async {
        final api = _Api(followups: items)..seenStatus = 404;
        await openChat(tester, api);
        expect(k('ask-followups'), findsNothing);
        await tester.enterText(k('ask-input'), 'Hi');
        await tapKey(tester, const ValueKey('ask-send'));
        expect(find.text('A calm answer to: Hi'), findsOneWidget);
        await tapKey(tester, const ValueKey('tab-4'));
        await tester.scrollUntilVisible(k('me-offers'), 200, scrollable: find.byType(Scrollable).first);
        expect(k('me-followups'), findsNothing);
        expect(k('dhruv-often-daily'), findsNothing);
      });
    }

    testWidgets('a page that cannot load offers another try', (tester) async {
      final api = _FailingList();
      await openChat(tester, api);
      unawaited(FollowupsPage.open(tester.element(find.byKey(tab))));
      await tester.pumpAndSettle();
      expect(k('followups-failed'), findsOneWidget);
      api.fails = false;
      await tapKey(tester, const ValueKey('followups-retry'));
      expect(k('followup-f1'), findsOneWidget);
    });
  });

  group('frequency', () {
    bool chosen(WidgetTester tester, String name) =>
        tester.widget<Material>(find.ancestor(of: k('dhruv-often-$name'), matching: find.byType(Material)).first).color == Night.text;

    for (final lang in ['en', 'hi']) {
      testWidgets('saves at once, and comes back with a word when it fails ($lang)', (tester) async {
        final api = _Api()..frequency = DhruvFrequency.daily;
        await pumpApp(tester, api: api, prefs: {'rashi': 4, 'lang': lang});
        await tapKey(tester, const ValueKey('tab-4'));
        await tapKey(tester, const ValueKey('dhruv-often-important'));
        expect(api.frequency, DhruvFrequency.important);
        expect(chosen(tester, 'important'), isTrue);
        expect(find.text(lang == 'hi' ? 'ध्रुव ख़ुद कितनी बार बात शुरू करे' : 'How often Dhruv starts a chat'), findsOneWidget);
        api.frequencyFails = true;
        await tapKey(tester, const ValueKey('dhruv-often-off'));
        expect(chosen(tester, 'important'), isTrue);
        expect(chosen(tester, 'off'), isFalse);
        expect(k('dhruv-often-error'), findsOneWidget);
        expect(logged('dhruv_frequency'), ['dhruv_frequency_changed {frequency: important}']);
      });
    }
  });

  group('frequency and accounts', () {
    testWidgets('a load that failed is tried again when Me comes back into view', (tester) async {
      final api = _Api()
        ..frequency = DhruvFrequency.daily
        ..frequencyFails = true;
      await pumpApp(tester, api: api, prefs: {'rashi': 4});
      await tapKey(tester, const ValueKey('tab-4'));
      expect(container(tester).read(dhruvFrequencyProvider), isNull);
      api.frequencyFails = false;
      await tapKey(tester, const ValueKey('tab-0'));
      await tapKey(tester, const ValueKey('tab-4'));
      await tester.scrollUntilVisible(k('dhruv-often-daily'), 200, scrollable: find.byType(Scrollable).hitTestable().first);
      api.frequencyFails = true; // and a later failure keeps the row
      await tapKey(tester, const ValueKey('tab-0'));
      await tapKey(tester, const ValueKey('tab-4'));
      expect(container(tester).read(dhruvFrequencyProvider)?.value, DhruvFrequency.daily);
    });

    testWidgets('the next account never sees or uses the choice of the one before', (tester) async {
      final api = _Api()..frequency = DhruvFrequency.off;
      await pumpApp(tester, api: api, prefs: {'rashi': 4});
      final c = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
      final frequency = c.read(dhruvFrequencyProvider.notifier);
      await tapKey(tester, const ValueKey('tab-4'));
      expect(c.read(dhruvFrequencyProvider)?.value, DhruvFrequency.off);

      // An answer for the first account is still on its way when the second one signs in.
      final hold = api.holdFrequency = Completer();
      unawaited(frequency.refresh());
      await c.read(authProvider.notifier).signOut();
      await tester.pumpAndSettle();
      expect(c.read(dhruvFrequencyProvider), isNull);
      api
        ..holdFrequency = null
        ..frequencyFails = true
        ..loginResult = AppUser.fromJson({...readyUser.toJson(), 'id': 'u2', 'email': 'ravi@example.com'});
      await c.read(authProvider.notifier).signIn();
      await tester.pumpAndSettle();
      expect(c.read(authProvider).user?.id, 'u2');
      hold.complete();
      await tapKey(tester, const ValueKey('tab-4'));
      expect(c.read(dhruvFrequencyProvider), isNull);
      expect(k('dhruv-often-off'), findsNothing);
      await frequency.set(DhruvFrequency.daily);
      expect(api.log.where((l) => l.startsWith('frequency:')), isEmpty);
    });
  });

  group('seen', () {
    late DateTime now;
    late Map<String, String>? pending;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    Future<(_Api, FakePush)> start(WidgetTester tester, {_Api? api, Map<String, String>? launchedBy}) async {
      now = DateTime.now();
      pending = launchedBy;
      messenger.setMockMethodCallHandler(dhruvPushChannel, (_) async {
        final p = pending;
        pending = null;
        return p;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(dhruvPushChannel, null));
      final push = FakePush();
      final a = api ?? _Api();
      await pumpApp(tester, api: a, prefs: {'rashi': 4}, overrides: [
        pushServiceProvider.overrideWithValue(push),
        dhruvPushChannelProvider.overrideWithValue(dhruvPushChannel),
        askClockProvider.overrideWithValue(() => now),
      ]);
      return (a, push);
    }

    Future<void> tapNotification(WidgetTester tester) async {
      pending = {'dhruv': '1', 'click_action': 'dhruv', 'type': 'followup', 'conversation_id': 'c1', 'body': 'Dhruv has a question for you'};
      await messenger.handlePlatformMessage(dhruvPushChannel.name, dhruvPushChannel.codec.encodeMethodCall(const MethodCall('actionAvailable')), (_) {});
      await tester.pumpAndSettle();
    }

    ForegroundPush arriving(String body) => ForegroundPush(title: 'Dhruv', body: body, dhruv: (conversationId: 'c1', type: 'daily', body: body));

    void later() => now = now.add(const Duration(minutes: 2));

    testWidgets('every way in is reported: tab, bar, screen button, bell, pushes, back from a page, back to the app', (tester) async {
      final (api, push) = await start(tester);
      api.inboxItems = [InboxItem(id: 1, title: 'Dhruv', body: 'Hello', action: 'dhruv', at: DateTime.now(), read: true)];
      expect(api.seenCalls, 0); // opening the app is not opening Dhruv
      Future<void> check(String way, Future<void> Function() open, {bool leave = true}) async {
        if (leave) await tapKey(tester, const ValueKey('tab-0'));
        later();
        final before = api.seenCalls;
        await open();
        await tester.pumpAndSettle();
        expect(api.seenCalls, before + 1, reason: way);
      }

      await check('tab', () => tapKey(tester, tab));
      await check('ask bar', () => tester.tap(find.byKey(const ValueKey('ask-bar')).first));
      await check('about a screen', () async => openDhruvTopic(tester.element(find.byKey(tab)), topic));
      await check('bell and links', () async => container(tester).read(pendingActionProvider.notifier).set('dhruv'));
      await check('photo or voice tip', () async => push.tap('dhruv_photo'));
      await check('push through Firebase', () async => push.tap('dhruv'));
      await check('push while he is on screen', () async => push.tap('dhruv'), leave: false);
      await check('his notification', () => tapNotification(tester));
      await check('his notification while he is on screen', () => tapNotification(tester), leave: false);
      await check('a message arriving on screen', () async {
        push.arrived.add(arriving('One'));
      }, leave: false);
      unawaited(FollowupsPage.open(tester.element(find.byKey(tab))));
      await tester.pumpAndSettle();
      await check('back from a page', () => tester.pageBack(), leave: false);
      await check('back to the app', () async {
        for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused, AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
          tester.binding.handleAppLifecycleStateChanged(s);
        }
      }, leave: false);

      await tapKey(tester, const ValueKey('tab-0'));
      later();
      final before = api.seenCalls;
      push.arrived.add(arriving('Two'));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(api.seenCalls, before); // not while another tab is showing
    });

    testWidgets('a follow-up notification from a cold start shows the newest message, and says nothing about the event', (tester) async {
      final api = _Api(messages: [
        for (var i = 0; i < 40; i++) ChatMessage(role: 'assistant', text: 'Message $i ${'long ' * (i % 7) * 12}'),
        reminder(text: 'How did the interview go?'),
      ]);
      await start(tester, api: api, launchedBy: {
        'dhruv': '1', 'click_action': 'dhruv', 'type': 'followup', 'conversation_id': 'c1', 'body': 'Dhruv has a question for you',
      });
      expect(api.seenCalls, 1);
      expect(find.text('How did the interview go?').hitTestable(), findsOneWidget);
      expect(k('reply-chip-0').hitTestable(), findsOneWidget);
      expect(find.text('Dhruv has a question for you'), findsNothing);
      expect(analyticsLog.events, contains('dhruv_message_open {type: followup}'));
      expect(analyticsLog.events.join(), isNot(contains('interview')));
    });

    testWidgets('opening it again loads a chat that had failed, and lets go of an attached screen', (tester) async {
      final (api, _) = await start(tester, api: _Api()..chatLoadFails = true);
      await tapKey(tester, tab);
      expect(k('ask-load-failed'), findsOneWidget);
      openDhruvTopic(tester.element(find.byKey(tab)), topic);
      await tester.pumpAndSettle();
      api
        ..chatLoadFails = false
        ..chatSaved = [reminder(text: 'How did it go?')];
      await tapNotification(tester);
      expect(find.text('How did it go?'), findsOneWidget);
      expect(k('ask-topic-chip'), findsNothing);
      expect(container(tester).read(dhruvSeenProvider), isNotNull);
    });
  });
}

class _SlowList extends _Api {
  _SlowList() : super(followups: [interview]);
  Completer<void>? hold;

  @override
  Future<List<DhruvFollowup>> followups() async {
    final items = await super.followups();
    if (hold != null) await hold!.future;
    return items;
  }
}

class _FailingList extends _Api {
  _FailingList() : super(followups: [interview]);
  bool fails = true;

  @override
  Future<List<DhruvFollowup>> followups() => fails ? throw ApiException('network') : super.followups();
}
