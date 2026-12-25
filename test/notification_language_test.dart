import 'package:astrodaily/core/reminders/local_reminders.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

Finder k(String key) => find.byKey(ValueKey(key));

void main() {
  testWidgets(
    'changing the app language re-plans active reminders and refreshes the channel',
    (tester) async {
      final api = await pumpApp(tester, prefs: {'rashi': 4});
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
      );
      final at = DateTime(2099, 1, 1, 9);
      final ok = await container.read(reminderBookProvider.notifier).set(
            kind: 'timing_window',
            id: 42,
            at: at,
            title: 'Amrit opens in 15 min',
            titleEn: 'Amrit',
            titleHi: 'अमृत',
            body: '09:00–10:00',
          );
      expect(ok, isTrue);
      expect(reminderLog.scheduled.single.title, 'Amrit opens in 15 min');

      await tester.tap(k('tab-4'));
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('lang-hi'));

      expect(api.log, contains('update:lang=hi'));
      expect(reminderLog.channelRefreshes, 1);
      expect(reminderLog.scheduled.last.id, 42);
      expect(reminderLog.scheduled.last.title, 'अमृत 15 मिनट में शुरू');
    },
  );
}
