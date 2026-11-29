import 'package:astrodaily/core/state/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  testWidgets('tapping a notification opens the screen it names', (tester) async {
    final push = FakePush();
    await pumpApp(tester, prefs: {'rashi': 4}, overrides: [pushServiceProvider.overrideWithValue(push)]);
    expect(find.text('Sounds'), findsWidgets);
    push.tapped.add('sounds');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('scene-sleep')), findsOneWidget); // the Sounds tab is showing
    expect(analyticsLog.events, contains('push_open {action: sounds}'));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('premium opens the paywall, and an unknown name does nothing', (tester) async {
    final push = FakePush();
    await pumpApp(tester, prefs: {'rashi': 4}, overrides: [pushServiceProvider.overrideWithValue(push)]);
    push.tapped.add('nowhere');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('paywall-close')), findsNothing);
    push.tapped.add('premium');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('paywall-close')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
