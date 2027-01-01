import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/api/chat.dart';
import 'package:astrodaily/features/ask/open_dhruv.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  const tab = ValueKey('tab-2');
  const left = ValueKey('ask-left');
  const topic = AskTopic(source: 'today', label: 'Today', note: 'A good window at noon', starters: ['Why noon?']);

  for (final (premium, count, shown) in [(true, 29, false), (true, 6, false), (true, 5, true), (false, 29, true), (false, 2, true)]) {
    final who = premium ? 'Premium' : 'a free account';
    final what = shown ? 'sees' : 'does not see';

    testWidgets('$who with $count left $what the count in the main chat', (tester) async {
      final api = FakeApi()
        ..chatLeft = count
        ..sub = Subscription(premium: premium, provider: 'fake');
      await pumpApp(tester, api: api, prefs: {'rashi': 4});
      await tapKey(tester, tab);
      await tapKey(tester, const ValueKey('ask-suggestion-0'));
      expect(api.chatSent, hasLength(1));
      expect(find.byKey(left), shown ? findsOneWidget : findsNothing);
    });

    testWidgets('$who with $count left $what the count in a topic chat', (tester) async {
      final api = FakeApi()
        ..chatTopicLeft = count
        ..sub = Subscription(premium: premium, provider: 'fake');
      await pumpApp(tester, api: api, prefs: {'rashi': 4});
      await tapKey(tester, tab);
      openDhruvTopic(tester.element(find.byKey(tab)), topic);
      await tester.pumpAndSettle();
      await sendTopicStarter(tester, api);
      expect(find.byKey(left), shown ? findsOneWidget : findsNothing);
      if (shown) {
        expect(
          find.text('$count ${premium ? '' : 'free '}questions left today'),
          findsOneWidget,
        );
      }
    });
  }
}
