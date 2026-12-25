import 'package:astrodaily/features/ask/ask_screen.dart';
import 'package:astrodaily/features/today/planet_story_page.dart';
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
  testWidgets('"Ask about this" on the worship screen opens Dhruv with that day’s context and starter questions', (tester) async {
    final api = await openWorship(tester);
    await tester.scrollUntilVisible(k('ask-about-worship'), 200, scrollable: find.descendant(of: find.byType(WorshipPage), matching: find.byType(Scrollable)).first);
    await tester.tap(k('ask-about-worship'));
    await tester.pumpAndSettle();
    expect(find.byType(AskScreen), findsOneWidget);
    expect(find.byType(WorshipPage), findsNothing);
    expect(api.chatRequests, isEmpty);
    expect(find.text('About: Tuesday worship: Hanuman'), findsOneWidget);
    expect(find.text('Why this deity on this day?'), findsOneWidget);
    expect(find.text('How is my day today?'), findsNothing); // the Ask tab's generic questions are not shown here
    final topic = await sendTopicStarter(tester, api, index: 1);
    expect(topic.source, 'worship');
    expect(topic.label, 'Tuesday worship: Hanuman');
    expect(topic.note, contains('Om Hanumate Namah'));
    expect(api.chatSent, ['What does the mantra mean?']);
    expect(find.text('A calm answer to: What does the mantra mean?'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('typed follow-ups share the same thread until the topic tag is dismissed', (tester) async {
    final api = await openWorship(tester);
    await tester.scrollUntilVisible(k('ask-about-worship'), 200, scrollable: find.descendant(of: find.byType(WorshipPage), matching: find.byType(Scrollable)).first);
    await tester.tap(k('ask-about-worship'));
    await tester.pumpAndSettle();
    final topic = await sendTopicStarter(tester, api);
    await tester.enterText(k('ask-input'), 'Can I do that tomorrow?');
    await tapKey(tester, const ValueKey('ask-send'));
    expect(api.chatRequests.last.topic, same(topic));
    expect(k('ask-topic-chip'), findsOneWidget);

    await tapKey(tester, const ValueKey('ask-topic-dismiss'));
    expect(k('ask-topic-chip'), findsNothing);
    await tester.enterText(k('ask-input'), 'How is my day?');
    await tapKey(tester, const ValueKey('ask-send'));
    expect(api.chatRequests.last.topic, isNull);
    expect(api.chatRequests.map((request) => request.conversationId).toSet(), hasLength(1));
    expect(analyticsLog.events.where((event) => event.startsWith('ask_message_sent')), [
      'ask_message_sent {source: app}',
      'ask_message_sent {source: app}',
      'ask_message_sent {source: app}',
    ]);
  });

  testWidgets('Today’s area sheet and suggestion card open Dhruv with their own context', (tester) async {
    tester.view.physicalSize = const Size(1080, 3600);
    addTearDown(tester.view.resetPhysicalSize);
    final api = await pumpApp(tester, prefs: {'rashi': 4});
    await tapKey(tester, const ValueKey('area-tile-career'));
    expect(find.byType(BottomSheet), findsOneWidget);
    await tapKey(tester, const ValueKey('area-sheet-ask'));
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(AskScreen), findsOneWidget);
    final area = await sendTopicStarter(tester, api);
    expect(area.source, 'today');
    expect(area.label, '5 Nov Career');
    expect(area.label, isNot(contains('2025-11-05')));
    expect(area.note, contains('Career scores'));

    await tapKey(tester, const ValueKey('tab-0'));
    final askWhy = find.descendant(of: k('suits-card'), matching: find.text('Ask why'));
    await tester.ensureVisible(askWhy);
    await tester.pumpAndSettle();
    await tester.tap(askWhy);
    await tester.pumpAndSettle();
    expect(find.byType(AskScreen), findsOneWidget);
    final suggestion = await sendTopicStarter(tester, api);
    expect(suggestion.source, 'today');
    expect(suggestion.label, 'Suits today');
    expect(api.chatSent.last, 'Why does this suit me today?');
    expect(analyticsLog.events, contains('why_tap {topic: suits_today, premium: 1}'));
  });

  testWidgets('the planet card closes and carries planet context into Dhruv', (tester) async {
    final api = await pumpApp(tester, prefs: {'rashi': 4});
    tester.state<NavigatorState>(find.byType(Navigator).first).push(
      MaterialPageRoute(builder: (_) => const PlanetStoryPage()),
    );
    await tester.pumpAndSettle();
    await tapKey(tester, const ValueKey('ask-about-planet'));
    expect(find.byType(PlanetStoryPage), findsNothing);
    expect(find.byType(AskScreen), findsOneWidget);
    expect((await sendTopicStarter(tester, api)).source, 'planet');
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
