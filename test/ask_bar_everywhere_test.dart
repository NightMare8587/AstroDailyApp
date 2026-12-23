import 'package:astrodaily/core/api/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

Finder k(String key) => find.byKey(ValueKey(key));
const me = BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', birthTime: '07:45', placeName: 'Pune, Maharashtra', moonSign: 4);

void main() {
  testWidgets('the chat bar is above the tabs on every tab but Ask, and opens the Ask tab', (tester) async {
    await pumpApp(tester, api: FakeApi()..profiles.add(me));
    for (final tab in [0, 1, 3, 4]) {
      await tester.tap(k('tab-$tab'));
      await tester.pumpAndSettle();
      expect(k('ask-bar'), findsOneWidget, reason: 'tab $tab');
    }
    await tester.tap(k('tab-1'));
    await tester.pumpAndSettle();
    expect(find.text('Ask about your chart…'), findsOneWidget);
    await tester.tap(k('ask-bar'));
    await tester.pumpAndSettle();
    expect(k('ask-bar'), findsNothing); // on the Ask tab itself there is no bar: it is the chat
  });

  testWidgets('Calendar, Muhurta and Date check each carry the bar, and it opens a chat about the page', (tester) async {
    final api = FakeApi()..profiles.add(me);
    await pumpApp(tester, api: api);
    tester.view.physicalSize = const Size(1080, 4800);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.tap(k('open-calendar'));
    await tester.pumpAndSettle();
    expect(find.text('Ask about this date…'), findsOneWidget);
    for (final entry in ['open-muhurta', 'open-datecheck']) {
      await tapKey(tester, ValueKey(entry));
      expect(k('ask-bar'), findsOneWidget, reason: entry);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    await tester.tap(k('ask-bar'));
    await tester.pumpAndSettle();
    expect(api.topicChats.single.source, 'calendar'); // a chat about the selected day
    expect(k('ask-topic-chip'), findsOneWidget);
  });
}
