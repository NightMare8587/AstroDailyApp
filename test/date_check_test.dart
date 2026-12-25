import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/features/calendar/date_check_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

Finder k(String key) => find.byKey(ValueKey(key));

Future<FakeApi> open(WidgetTester tester, {bool full = true, Map<String, Object> prefs = const {}}) async {
  final api = FakeApi()
    ..dateCheckFull = full
    ..profiles.add(const BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', birthTime: '07:45', placeName: 'Pune, Maharashtra', moonSign: 4));
  api.sub = full ? const Subscription(premium: true, plan: 'monthly', provider: 'fake') : const Subscription(premium: false, provider: 'fake');
  await pumpApp(tester, api: api, prefs: prefs);
  tester.view.physicalSize = const Size(1080, 3200);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.tap(k('open-calendar'));
  await tester.pumpAndSettle();
  await tester.tap(k('open-datecheck'));
  await tester.pumpAndSettle();
  return api;
}

void main() {
  sheetTests();
  testWidgets('Premium: the verdict, the best times, every reason and better days; tapping a better day checks it', (tester) async {
    final api = await open(tester);
    expect(find.byType(DateCheckPage), findsOneWidget);
    expect(api.dateChecks.single.$1, 'travel');
    expect(k('dc-verdict'), findsOneWidget);
    expect(k('dc-window'), findsOneWidget);
    expect(find.textContaining('Pushya nakshatra is favourable'), findsOneWidget);
    expect(k('dc-full-locked'), findsNothing);
    expect(find.text('Why?'), findsOneWidget); // the test window has no reason
    await tapKey(tester, const ValueKey('dc-verdict-why'));
    final sheet = find.byType(BottomSheet);
    expect(find.descendant(of: sheet, matching: find.text('Pushya nakshatra is favourable')), findsOneWidget);
    Navigator.of(tester.element(sheet)).pop();
    await tester.pumpAndSettle();
    final better = find.byWidgetPredicate((w) => w.key is ValueKey && (w.key as ValueKey).value.toString().startsWith('dc-better-'));
    await tester.ensureVisible(better);
    await tester.pumpAndSettle();
    await tester.tap(better);
    await tester.pumpAndSettle();
    expect(api.dateChecks.length, 2);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a free account: the verdict and one reason for a few activities, the rest locked', (tester) async {
    final api = await open(tester, full: false);
    expect(k('dc-verdict'), findsOneWidget);
    expect(k('dc-reason'), findsOneWidget);
    expect(k('dc-full-locked'), findsOneWidget); // times, reasons and better days are Premium
    expect(k('dc-window'), findsNothing);
    final reason = tester.widget<Text>(k('dc-reason')).data!;
    await tapKey(tester, const ValueKey('dc-verdict-why'));
    final sheet = find.byType(BottomSheet);
    expect(find.descendant(of: sheet, matching: find.text(reason)), findsOneWidget);
    expect(find.textContaining('Pushya'), findsNothing);
    expect(api.chatRequests, isEmpty);
    await tester.tap(find.text('Ask the guide'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(DateCheckPage), findsNothing);
    final topic = await sendTopicStarter(tester, api);
    expect(topic.source, 'datecheck');
    expect(topic.label, contains('Journey'));
    expect(topic.note, contains(reason));
    await tapKey(tester, const ValueKey('tab-0'));
    await tapKey(tester, const ValueKey('open-calendar'));
    await tapKey(tester, const ValueKey('open-datecheck'));
    await tapKey(tester, const ValueKey('dc-task-marriage'));
    expect(k('dc-task-locked'), findsOneWidget);
    expect(find.text('Why?'), findsNothing);
    expect(api.dateChecks.every((c) => c.$1 != 'marriage'), isTrue); // never asked the server
    await tapKey(tester, const ValueKey('dc-task-celebration'));
    expect(api.dateChecks.last.$1, 'celebration');
    expect(k('dc-verdict'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('"Ask about this" carries the activity, the date and the verdict into a chat', (tester) async {
    final api = await open(tester);
    await tester.tap(k('ask-bar')); // the pinned bar replaced the button
    await tester.pumpAndSettle();
    expect(find.text('Which date would you suggest instead?'), findsOneWidget);
    final t = await sendTopicStarter(tester, api);
    expect(t.source, 'datecheck');
    expect(t.note, contains('Planning'));
    await tester.pumpWidget(const SizedBox());
  });
}

void sheetTests() {
  testWidgets('"Pick another date" opens a month sheet; a day in it becomes the date and closes it', (tester) async {
    final api = await open(tester);
    final target = DateTime.now().add(const Duration(days: 9));
    await tester.tap(k('dc-date'));
    await tester.pumpAndSettle();
    if (target.month != DateTime.now().month) {
      await tester.tap(k('dc-sheet-next'));
      await tester.pumpAndSettle();
    }
    await tester.tap(k('dc-sheet-day-${target.day}'));
    await tester.pumpAndSettle();
    expect(k('dc-sheet-month'), findsNothing); // closed
    expect(api.dateChecks.last.$2.day, target.day); // and it checked that day
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Premium: the best window has a Remind me that plans a reminder', (tester) async {
    await open(tester);
    await tapKey(tester, const ValueKey('dc-remind'));
    expect(reminderLog.scheduled.single.id, greaterThan(8500000));
    expect(find.textContaining('Reminder set'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
