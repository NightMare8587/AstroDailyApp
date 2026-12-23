import 'package:astrodaily/core/api/billing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chart_test.dart' show openChart, k;
import 'helpers.dart';

const free = Subscription(premium: false, provider: 'fake');

Future<FakeApi> openFreeChart(WidgetTester tester) async {
  final api = FakeApi()..sub = free;
  await openChart(tester, api: api);
  return api;
}

void main() {
  testWidgets('a free account sees one Premium card on Core and a paying one does not', (tester) async {
    await openFreeChart(tester);
    await tester.scrollUntilVisible(k('chart-premium-card'), 200, scrollable: find.byType(Scrollable).first);
    expect(k('chart-premium-card'), findsOneWidget);
    await tapKey(tester, const ValueKey('chart-premium-card'));
    expect(k('paywall-title'), findsOneWidget);
  });

  testWidgets('a paying account has no Premium card on Core', (tester) async {
    await openChart(tester);
    expect(k('chart-premium-card'), findsNothing);
  });

  testWidgets('on a planet page the house reading and the aspects are locked for a free account', (tester) async {
    await openFreeChart(tester);
    await tapKey(tester, const ValueKey('core-sun'));
    expect(k('meaning-body'), findsOneWidget);
    await tester.scrollUntilVisible(k('meaning-aspects'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.descendant(of: k('meaning-house'), matching: find.byIcon(Icons.lock_outline_rounded), skipOffstage: false), findsOneWidget);
    expect(find.descendant(of: k('meaning-aspects'), matching: find.byIcon(Icons.lock_outline_rounded)), findsOneWidget);
    await tapKey(tester, const ValueKey('meaning-house'));
    expect(k('paywall-title'), findsOneWidget);
  });

  testWidgets('on a planet page a paying account has no locks', (tester) async {
    await openChart(tester);
    await tapKey(tester, const ValueKey('core-sun'));
    expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);
  });

  testWidgets('Chart scheme: Navamsa, D7 and D10 are locked for a free account, Moon is not', (tester) async {
    await openFreeChart(tester);
    await tapKey(tester, const ValueKey('chart-scheme'));
    await tapKey(tester, const ValueKey('chart-moon'));
    expect(k('moon-note'), findsOneWidget);
    await tapKey(tester, const ValueKey('chart-navamsa'));
    expect(k('paywall-title'), findsOneWidget);
  });

  testWidgets('Chart scheme: only the first planet readings are free', (tester) async {
    await openFreeChart(tester);
    await tapKey(tester, const ValueKey('chart-scheme'));
    await tester.scrollUntilVisible(k('readings-locked'), 300, scrollable: find.byType(Scrollable).first);
    expect(k('readings-locked'), findsOneWidget);
  });

  testWidgets('Chart scheme: a paying account reads every planet', (tester) async {
    await openChart(tester);
    await tapKey(tester, const ValueKey('chart-scheme'));
    expect(k('readings-locked'), findsNothing);
  });
}
