import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/api/chat.dart';
import 'package:astrodaily/core/voice/dhruv_voice.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

class _FakeVoice implements DhruvVoice {
  final listenLangs = <String>[];
  final speakCalls = <(String text, String lang, String id)>[];
  int stopListeningCalls = 0;
  int cancelListeningCalls = 0;
  int stopSpeakingCalls = 0;
  VoiceListenOutcome listenOutcome = VoiceListenOutcome.listening;
  VoiceSpeakOutcome speakOutcome = VoiceSpeakOutcome.speaking;

  void Function(String text, bool isFinal)? _onResult;
  void Function(String status)? _onStatus;
  void Function(String id)? _onDone;

  @override
  Future<VoiceListenOutcome> startListening({
    required String lang,
    required void Function(String text, bool isFinal) onResult,
    required void Function(String status) onStatus,
  }) async {
    listenLangs.add(lang);
    _onResult = onResult;
    _onStatus = onStatus;
    return listenOutcome;
  }

  void emitResult(String text, {bool isFinal = false}) {
    _onResult?.call(text, isFinal);
  }

  void emitStatus(String status) {
    _onStatus?.call(status);
  }

  @override
  Future<void> stopListening() async {
    stopListeningCalls++;
  }

  @override
  Future<void> cancelListening() async {
    cancelListeningCalls++;
  }

  @override
  Future<VoiceSpeakOutcome> speak(
    String text, {
    required String lang,
    required String id,
    required void Function(String id) onDone,
  }) async {
    speakCalls.add((text, lang, id));
    _onDone = onDone;
    return speakOutcome;
  }

  void emitSpeakDone(String id) {
    _onDone?.call(id);
  }

  @override
  Future<void> stopSpeaking() async {
    stopSpeakingCalls++;
  }

  @override
  void dispose() {}
}

class _VoiceApi extends FakeApi {
  @override
  Future<DhruvWelcome> dhruvWelcome({required String lang}) async => const DhruvWelcome(
        conversationId: 'dhruv-thread',
        message: 'Your Moon is steady today.',
        chips: ['What stands out?', 'Career?', 'Relationships?'],
        created: false,
      );

  @override
  Future<ChatHistory> chatConversation(String id) async => ChatHistory(
        id: id,
        kind: 'dhruv',
        messages: const [
          ChatMessage(role: 'assistant', text: 'Your Moon is steady today.'),
        ],
      );
}

Finder _k(String key) => find.byKey(ValueKey(key));

void _phone393(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(393, 873);
  tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetPadding);
}

void main() {
  test('MethodChannelDhruvVoice maps locales, outcomes and callbacks', () async {
    const channel = MethodChannel('test/voice');
    final voice = MethodChannelDhruvVoice(channel);
    final calls = <MethodCall>[];
    String nextResult = 'listening';
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'startListening') return nextResult;
      if (call.method == 'speak') return nextResult;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    String? heard;
    bool? finalFlag;
    String? lastStatus;
    expect(
      await voice.startListening(
        lang: 'hi',
        onResult: (t, f) {
          heard = t;
          finalFlag = f;
        },
        onStatus: (s) => lastStatus = s,
      ),
      VoiceListenOutcome.listening,
    );
    expect(calls.last.arguments, {'locale': 'hi-IN'});

    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(
        const MethodCall('speechResult', {'text': 'मेरा दिन कैसा है', 'final': true}),
      ),
      (_) {},
    );
    expect((heard, finalFlag), ('मेरा दिन कैसा है', true));

    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(const MethodCall('speechStatus', {'status': 'idle'})),
      (_) {},
    );
    expect(lastStatus, 'idle');

    nextResult = 'denied';
    expect(
      await voice.startListening(lang: 'en', onResult: (_, _) {}, onStatus: (_) {}),
      VoiceListenOutcome.denied,
    );
    expect(calls.last.arguments, {'locale': 'en-IN'});

    nextResult = 'speaking';
    String? doneId;
    expect(
      await voice.speak('Hello', lang: 'en', id: 'u1', onDone: (id) => doneId = id),
      VoiceSpeakOutcome.speaking,
    );
    expect(calls.last.arguments, {'text': 'Hello', 'locale': 'en-IN', 'id': 'u1'});
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(const MethodCall('speakDone', {'id': 'u1'})),
      (_) {},
    );
    expect(doneId, 'u1');

    await voice.stopListening();
    await voice.cancelListening();
    expect(calls.last.method, 'cancelListening');
    // Late speech callbacks after cancelListening are ignored
    heard = null;
    lastStatus = null;
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(
        const MethodCall('speechResult', {'text': 'stale text', 'final': true}),
      ),
      (_) {},
    );
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(const MethodCall('speechStatus', {'status': 'error'})),
      (_) {},
    );
    expect(heard, isNull);
    expect(lastStatus, isNull);
    await voice.stopSpeaking();
    voice.dispose();
  });

  testWidgets('tapping Send while listening cancels voice so late onResults never restores sent text', (tester) async {
    _phone393(tester);
    final voice = _FakeVoice();
    final api = _VoiceApi();
    await pumpApp(
      tester,
      api: api,
      prefs: {'rashi': 4, 'dhruv_welcome_seen:${readyUser.id}': true},
      overrides: [dhruvVoiceProvider.overrideWithValue(voice)],
    );
    await tapKey(tester, const ValueKey('tab-2'));

    await tester.tap(_k('ask-mic'));
    await tester.pump();
    voice.emitResult('my question');
    await tester.pump();
    expect(tester.widget<TextField>(_k('ask-input')).controller?.text, 'my question');

    await tapKey(tester, const ValueKey('ask-send'));
    expect(api.chatSent, ['my question']);
    expect(voice.cancelListeningCalls, 1);
    expect(tester.widget<TextField>(_k('ask-input')).controller?.text, isEmpty);

    // Late Android onResults / onError arriving after Send are ignored
    voice.emitResult('my question', isFinal: true);
    voice.emitStatus('error');
    await tester.pump();
    expect(tester.widget<TextField>(_k('ask-input')).controller?.text, isEmpty);
  });

  testWidgets('free mic puts speech in input without auto-sending, fits 393px, and respects daily limit', (tester) async {
    _phone393(tester);
    final voice = _FakeVoice();
    final api = _VoiceApi()
      ..sub = const Subscription(premium: false)
      ..chatLeft = 0;

    await pumpApp(
      tester,
      api: api,
      prefs: {'rashi': 4, 'dhruv_welcome_seen:${readyUser.id}': true},
      overrides: [dhruvVoiceProvider.overrideWithValue(voice)],
    );
    await tapKey(tester, const ValueKey('tab-2'));

    // Never asks for mic permission before first tap
    expect(voice.listenLangs, isEmpty);
    expect(_k('ask-mic'), findsOneWidget);
    expect(_k('ask-attach'), findsOneWidget);
    expect(_k('ask-send'), findsOneWidget);
    expect(tester.getRect(_k('ask-mic')).right, lessThanOrEqualTo(tester.getRect(_k('ask-input')).right));
    expect(tester.takeException(), isNull);

    await tester.tap(_k('ask-mic'));
    await tester.pump();
    expect(voice.listenLangs, ['en']);
    expect(
      analyticsLog.events,
      containsAll(['dhruv_mic_tap {lang: en}', 'dhruv_mic_permission {granted: 1}']),
    );

    voice.emitResult('how is my career', isFinal: true);
    await tester.pump();

    // Text goes into box for user to edit; never auto-sent
    final field = tester.widget<TextField>(_k('ask-input'));
    expect(field.controller?.text, 'how is my career');
    expect(api.chatSent, isEmpty);

    // User edits and sends -> hits normal limit -> composer + mic replaced by limit bar
    await tester.enterText(_k('ask-input'), 'how is my career today?');
    await tapKey(tester, const ValueKey('ask-send'));
    expect(api.chatSent, ['how is my career today?']);
    expect(_k('ask-mic'), findsNothing);
    expect(_k('dhruv-premium-card'), findsOneWidget);
  });

  testWidgets('mic handles denied permission and missing speech recogniser gracefully in Hindi', (tester) async {
    _phone393(tester);
    final voice = _FakeVoice()..listenOutcome = VoiceListenOutcome.denied;
    await pumpApp(
      tester,
      api: _VoiceApi(),
      prefs: {'rashi': 4, 'lang': 'hi', 'dhruv_welcome_seen:${readyUser.id}': true},
      overrides: [dhruvVoiceProvider.overrideWithValue(voice)],
    );
    await tapKey(tester, const ValueKey('tab-2'));

    await tester.tap(_k('ask-mic'));
    await tester.pumpAndSettle();
    expect(voice.listenLangs, ['hi']);
    expect(_k('voice-mic-denied'), findsOneWidget);
    expect(analyticsLog.events, contains('dhruv_mic_permission {granted: 0}'));

    // Let the SnackBar dismiss before tapping mic again
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();

    voice.listenOutcome = VoiceListenOutcome.unavailable;
    await tester.tap(_k('ask-mic'));
    await tester.pumpAndSettle();
    expect(_k('voice-no-recognizer'), findsOneWidget);
  });

  testWidgets('speaker button sends free users to paywall; premium users toggle TTS and stop on tab leave or background', (tester) async {
    _phone393(tester);
    final voice = _FakeVoice();
    final api = _VoiceApi()..sub = const Subscription(premium: false);

    await pumpApp(
      tester,
      api: api,
      prefs: {'rashi': 4, 'dhruv_welcome_seen:${readyUser.id}': true},
      overrides: [dhruvVoiceProvider.overrideWithValue(voice)],
    );
    await tapKey(tester, const ValueKey('tab-2'));

    expect(_k('dhruv-speak-0'), findsOneWidget);
    await tester.tap(_k('dhruv-speak-0'));
    await tester.pumpAndSettle();
    expect(voice.speakCalls, isEmpty);
    expect(analyticsLog.events, contains('paywall_view {source: ask_voice}'));
    await tester.pumpWidget(const SizedBox());

    final premiumVoice = _FakeVoice();
    await pumpApp(
      tester,
      api: _VoiceApi()..sub = const Subscription(premium: true, plan: 'monthly', provider: 'fake'),
      prefs: {'rashi': 4, 'dhruv_welcome_seen:${readyUser.id}': true},
      overrides: [dhruvVoiceProvider.overrideWithValue(premiumVoice)],
    );
    await tapKey(tester, const ValueKey('tab-2'));

    // Start speaking
    await tester.tap(_k('dhruv-speak-0'));
    await tester.pump();
    expect(premiumVoice.speakCalls.length, 1);
    expect(premiumVoice.speakCalls.single.$1, 'Your Moon is steady today.');
    expect(analyticsLog.events, contains('dhruv_speak_tap {action: start, lang: en}'));

    // Tap again to stop
    await tester.tap(_k('dhruv-speak-0'));
    await tester.pump();
    expect(premiumVoice.stopSpeakingCalls, 1);
    expect(analyticsLog.events, contains('dhruv_speak_tap {action: stop, lang: en}'));

    // Start speaking again, then switch tab -> stops speaking
    await tester.tap(_k('dhruv-speak-0'));
    await tester.pump();
    await tapKey(tester, const ValueKey('tab-0'));
    expect(premiumVoice.stopSpeakingCalls, 2);

    // Return to Dhruv, start speaking, then background app -> stops speaking
    await tapKey(tester, const ValueKey('tab-2'));
    await tester.tap(_k('dhruv-speak-0'));
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(premiumVoice.stopSpeakingCalls, 3);
  });

  testWidgets('speaker handles missing TTS voice gracefully', (tester) async {
    _phone393(tester);
    final voice = _FakeVoice()..speakOutcome = VoiceSpeakOutcome.unavailable;
    await pumpApp(
      tester,
      api: _VoiceApi()..sub = const Subscription(premium: true, plan: 'monthly', provider: 'fake'),
      prefs: {'rashi': 4, 'dhruv_welcome_seen:${readyUser.id}': true},
      overrides: [dhruvVoiceProvider.overrideWithValue(voice)],
    );
    await tapKey(tester, const ValueKey('tab-2'));

    await tester.tap(_k('dhruv-speak-0'));
    await tester.pumpAndSettle();
    expect(_k('voice-no-tts'), findsOneWidget);
  });
}
