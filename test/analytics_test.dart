import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'auth_test.dart' show newUser, consentedUser;
import 'helpers.dart';

void main() {
  testWidgets('switching tabs is recorded', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4});
    await tester.tap(find.byKey(const ValueKey('tab-3')));
    await tester.pumpAndSettle();
    expect(analyticsLog.events, contains('tab_view {tab: sounds}'));
  });

  testWidgets('playing a sound and setting its timer are recorded, without anything personal', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4});
    await tester.tap(find.byKey(const ValueKey('tab-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('scene-sleep')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('timer-15')));
    await tester.pump();
    expect(analyticsLog.events, contains('sound_play {sound: noise:brown, kind: scene}'));
    expect(analyticsLog.events, contains('sound_timer {minutes: 15}'));
  });

  testWidgets('collection is off on the launch screen, off for an account that has not agreed, on once it has', (tester) async {
    await pumpAuthApp(tester, prefs: {'rashi': 4}, api: FakeApi()..loginResult = consentedUser);
    expect(analyticsLog.collecting, isFalse); // nobody has agreed to anything yet
    await tester.tap(find.byKey(const ValueKey('sign-in')));
    await tester.pumpAndSettle();
    expect(analyticsLog.collecting, isTrue); // the account has agreed
    expect(analyticsLog.events, contains('login {method: google}'));
  });

  testWidgets('a new account is not collected until it finishes setup', (tester) async {
    await pumpAuthApp(tester, prefs: {'rashi': 4}, api: FakeApi()..loginResult = newUser);
    await tester.tap(find.byKey(const ValueKey('sign-in')));
    await tester.pumpAndSettle();
    expect(analyticsLog.collecting, isFalse);
    expect(analyticsLog.events, isEmpty);
    expect(analyticsLog.props, isEmpty);
  });
}
