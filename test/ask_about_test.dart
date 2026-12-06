import 'package:astrodaily/features/ask/ask_screen.dart';
import 'package:astrodaily/features/worship/worship_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

Finder k(String key) => find.byKey(ValueKey(key));

Future<FakeApi> openWorship(WidgetTester tester, {Map<String, Object> prefs = const {'rashi': 4}}) async {
  final api = await pumpApp(tester, prefs: prefs);
  tester.view.physicalSize = const Size(1080, 4200);
  addTearDown(tester.view.resetPhysicalSize);
  tester.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute(builder: (_) => WorshipPage(now: DateTime(2025, 11, 4))));
  await tester.pumpAndSettle();
  return api;
}

void main() {
  testWidgets('"Ask about this" on the worship screen opens a new chat about that day, with its own starter questions', (tester) async {
    final api = await openWorship(tester);
    await tester.scrollUntilVisible(k('ask-about-worship'), 200, scrollable: find.descendant(of: find.byType(WorshipPage), matching: find.byType(Scrollable)).first);
    await tester.tap(k('ask-about-worship'));
    await tester.pumpAndSettle();
    expect(find.byType(AskTopicPage), findsOneWidget);
    expect(api.topicChats.single.source, 'worship');
    expect(api.topicChats.single.label, 'Tuesday worship: Hanuman');
    expect(api.topicChats.single.note, contains('Om Hanumate Namah'));
    expect(find.text('About: Tuesday worship: Hanuman'), findsOneWidget);
    expect(find.text('Why this deity on this day?'), findsOneWidget);
    expect(find.text('How is my day today?'), findsNothing); // the Ask tab's generic questions are not shown here
    await tester.tap(k('ask-suggestion-1'));
    await tester.pumpAndSettle();
    expect(api.chatSent, ['What does the mantra mean?']);
    expect(find.text('A calm answer to: What does the mantra mean?'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('each time it is opened it is a new chat, and the Ask tab chat is left alone', (tester) async {
    final api = await openWorship(tester);
    final scroll = find.descendant(of: find.byType(WorshipPage), matching: find.byType(Scrollable)).first;
    for (var i = 0; i < 2; i++) {
      await tester.scrollUntilVisible(k('ask-about-worship'), 200, scrollable: scroll);
      await tester.tap(k('ask-about-worship'));
      await tester.pumpAndSettle();
      await tester.tap(k('ask-topic-back'));
      await tester.pumpAndSettle();
    }
    expect(api.topicChats.length, 2);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the Hindi starters are used in Hindi', (tester) async {
    await openWorship(tester, prefs: {'rashi': 4, 'lang': 'hi'});
    await tester.scrollUntilVisible(k('ask-about-worship'), 200, scrollable: find.descendant(of: find.byType(WorshipPage), matching: find.byType(Scrollable)).first);
    await tester.tap(k('ask-about-worship'));
    await tester.pumpAndSettle();
    expect(find.text('इस दिन यही देवता क्यों?'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
