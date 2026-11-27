import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  testWidgets('four tabs switch screens', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4});
    expect(find.text('Today'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('tab-1')));
    await tester.pumpAndSettle();
    expect(find.textContaining('birth chart'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('tab-2')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ask the guide'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('tab-3')));
    await tester.pumpAndSettle();
    expect(find.text('Language'), findsOneWidget);
  });

  testWidgets('switching language on Me persists and relabels the tabs', (tester) async {
    final api = await pumpApp(tester, prefs: {'rashi': 4});
    await tester.tap(find.byKey(const ValueKey('tab-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('lang-hi')));
    await tester.pumpAndSettle();
    expect(find.text('भाषा'), findsOneWidget);
    expect(find.text('कुंडली'), findsOneWidget); // the Chart tab label
    await tester.tap(find.byKey(const ValueKey('tab-0')));
    await tester.pumpAndSettle();
    expect(api.calls.last.lang, 'hi'); // Today re-fetched in Hindi
  });

  testWidgets('changing the Moon sign on Me reloads Today for it', (tester) async {
    final api = await pumpApp(tester, prefs: {'rashi': 4});
    await tester.tap(find.byKey(const ValueKey('tab-3')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('rashi-11')));
    await tester.tap(find.byKey(const ValueKey('rashi-11')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-0')));
    await tester.pumpAndSettle();
    expect(api.calls.last.rashi, 11);
    expect(find.text('Aquarius'), findsOneWidget);
  });
}
