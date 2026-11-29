import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  testWidgets('five tabs switch screens', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4});
    expect(find.text('Today'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('tab-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('chart-add-birth')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('tab-2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ask-input')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('tab-4')));
    await tester.pumpAndSettle();
    expect(find.text('Language'), findsOneWidget);
  });

  testWidgets('switching language on Me persists and relabels the tabs', (tester) async {
    final api = await pumpApp(tester, prefs: {'rashi': 4});
    await tester.tap(find.byKey(const ValueKey('tab-4')));
    await tester.pumpAndSettle();
    await tapKey(tester, const ValueKey('lang-hi'));
    expect(find.text('भाषा'), findsOneWidget);
    expect(find.text('कुंडली'), findsOneWidget); // the Chart tab label
    await tester.tap(find.byKey(const ValueKey('tab-0')));
    await tester.pumpAndSettle();
    expect(api.calls.last.lang, 'hi'); // Today re-fetched in Hindi
  });

  testWidgets('the Me tab has no Moon sign picker: the sign is worked out from the birth details', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4});
    await tester.tap(find.byKey(const ValueKey('tab-4')));
    await tester.pumpAndSettle();
    expect(find.text('Language'), findsOneWidget); // the Me tab is showing
    expect(find.byKey(const ValueKey('rashi-4')), findsNothing);
    expect(find.text('Moon sign'), findsNothing);
    expect(find.text('Aries'), findsNothing);
  });
}
