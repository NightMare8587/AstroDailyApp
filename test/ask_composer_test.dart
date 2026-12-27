import 'dart:convert';
import 'dart:typed_data';

import 'package:astrodaily/core/api/chat.dart';
import 'package:astrodaily/core/media/photo_picker.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/auth/token_store.dart';
import 'package:astrodaily/core/state/auth.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:astrodaily/core/theme/theme.dart';
import 'package:astrodaily/core/theme/tokens.dart';
import 'package:astrodaily/features/ask/ask_screen.dart';
import 'package:astrodaily/features/ask/open_dhruv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

Finder k(String key) => find.byKey(ValueKey(key));

final _preview = Uint8List.fromList(base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
));

class _Picker implements PhotoPicker {
  @override
  Future<ChatPhoto?> pick(PhotoSource source) async => ChatPhoto(bytes: _preview);
}

const _topic = AskTopic(
  source: 'today',
  label: 'Topic: 25 Dec Money',
  note: 'Money scores 4 out of 5 today.',
  starters: ['Why is money strong today?', 'What should I avoid?', 'When is a good time?'],
);

Future<FakeApi> openTopic(WidgetTester tester, {Map<String, Object> prefs = const {'rashi': 4}, List<Override> overrides = const []}) async {
  final api = await pumpApp(tester, prefs: prefs, overrides: overrides);
  openDhruvTopic(tester.element(k('tab-0')), _topic);
  await tester.pumpAndSettle();
  return api;
}

void main() {
  testWidgets('the attach button sits inside the input field; the topic tag is slim; the disclaimer is in the message list', (tester) async {
    await openTopic(tester);
    expect(find.ancestor(of: k('ask-attach'), matching: k('ask-input')), findsOneWidget);
    final tagHeight = tester.getSize(k('ask-topic-chip')).height;
    expect(tagHeight, inInclusiveRange(28, 34));
    expect(find.ancestor(of: k('ask-disclaimer'), matching: find.byType(ListView)), findsOneWidget);
    expect(find.byKey(const ValueKey('ask-input')), findsOneWidget);
    expect(k('ask-send'), findsOneWidget);
  });

  testWidgets('topic starter chips hide while the keyboard is open and once a question has been sent', (tester) async {
    final api = await openTopic(tester);
    expect(k('ask-suggestion-0'), findsOneWidget);

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    tester.binding.handleMetricsChanged();
    await tester.pumpAndSettle();
    expect(k('ask-suggestion-0'), findsNothing);
    tester.view.resetViewInsets();
    tester.binding.handleMetricsChanged();
    await tester.pumpAndSettle();
    expect(k('ask-suggestion-0'), findsOneWidget);

    await tapKey(tester, const ValueKey('ask-suggestion-0'));
    expect(api.chatRequests.last.topic, same(_topic));
    expect(k('ask-suggestion-0'), findsNothing);
    expect(k('ask-topic-chip'), findsOneWidget);
  });

  testWidgets('the input keeps the cursor when the keyboard opens in a topic chat', (tester) async {
    await openTopic(tester);
    await tester.tap(k('ask-input'));
    await tester.pump();
    bool focused() => tester.state<EditableTextState>(find.descendant(of: k('ask-input'), matching: find.byType(EditableText))).widget.focusNode.hasFocus;
    expect(focused(), isTrue);

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    tester.binding.handleMetricsChanged();
    await tester.pumpAndSettle();
    expect(k('ask-suggestion-0'), findsNothing);
    expect(focused(), isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('the bottom stays inside 360 px in Hindi at large text with a topic, preview and notice', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400); // 360 x 800 dp
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({'city_asked': true, 'rashi': 4, 'lang': 'hi'});
    final sp = await SharedPreferences.getInstance();
    const hiUser = AppUser(
      id: 'u1', email: 'asha@example.com', name: 'Asha Verma', firstName: 'Asha', lastName: 'Verma',
      dateOfBirth: '1990-01-02', onboarded: true, consentVersion: '2026-11', language: 'hi',
    );
    final api = FakeApi()..account = hiUser;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        apiClientProvider.overrideWithValue(api),
        tokenStoreProvider.overrideWithValue(MemoryTokenStore()..value = savedSession(hiUser)),
        analyticsBackendProvider.overrideWithValue(RecordingAnalytics()),
        photoPickerProvider.overrideWithValue(_Picker()),
      ],
      child: MaterialApp(
        theme: buildTheme(),
        darkTheme: buildTheme(),
        themeMode: ThemeMode.dark,
        home: const Scaffold(
          backgroundColor: Night.night950,
          body: SafeArea(child: AskScreen(active: true, topic: _topic)),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(k('ask-attach'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(k('ask-photo-gallery'));
    await tester.pumpAndSettle();
    expect(k('ask-photo-preview'), findsOneWidget);
    expect(k('ask-photo-notice'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(k('ask-input'), findsOneWidget);
  });
}
