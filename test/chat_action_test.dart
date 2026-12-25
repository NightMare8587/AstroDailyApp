import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

Finder k(String key) => find.byKey(ValueKey(key));

void main() {
  for (final (lang, label) in [('en', 'Open Compatibility'), ('hi', 'कुंडली मिलान खोलें')]) {
    testWidgets('an open_match action from Dhruv shows a button that opens Compatibility in $lang', (tester) async {
      final api = FakeApi()..chatAction = 'open_match';
      await pumpApp(tester, api: api, prefs: {'rashi': 4, 'lang': lang});
      await tapKey(tester, const ValueKey('tab-2'));
      await tester.enterText(k('ask-input'), 'Am I compatible with my partner?');
      await tapKey(tester, const ValueKey('ask-send'));
      expect(k('ask-action-open-match'), findsOneWidget);
      expect(find.text(label), findsOneWidget);
      await tester.tap(k('ask-action-open-match'));
      await tester.pumpAndSettle();
      expect(k('match-add'), findsOneWidget); // the existing Compatibility screen (MatchPage) is open
    });
  }

  testWidgets('without an action no compatibility button is shown', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4});
    await tapKey(tester, const ValueKey('tab-2'));
    await tester.enterText(k('ask-input'), 'What suits today?');
    await tapKey(tester, const ValueKey('ask-send'));
    expect(k('ask-action-open-match'), findsNothing);
  });
}
