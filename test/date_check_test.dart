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
  testWidgets('Premium: the verdict, the best times, every reason and better days; tapping a better day checks it', (tester) async {
    final api = await open(tester);
    expect(find.byType(DateCheckPage), findsOneWidget);
    expect(api.dateChecks.single.$1, 'travel');
    expect(k('dc-verdict'), findsOneWidget);
    expect(k('dc-window'), findsOneWidget);
    expect(find.textContaining('Pushya nakshatra is favourable'), findsOneWidget);
    expect(k('dc-full-locked'), findsNothing);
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
    await tester.tap(k('dc-task-marriage'));
    await tester.pumpAndSettle();
    expect(k('dc-task-locked'), findsOneWidget);
    expect(api.dateChecks.every((c) => c.$1 != 'marriage'), isTrue); // never asked the server
    await tester.tap(k('dc-task-celebration'));
    await tester.pumpAndSettle();
    expect(api.dateChecks.last.$1, 'celebration');
    expect(k('dc-verdict'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('"Ask about this" carries the activity, the date and the verdict into a chat', (tester) async {
    final api = await open(tester);
    await tester.ensureVisible(k('ask-about-datecheck'));
    await tester.pumpAndSettle();
    await tester.tap(k('ask-about-datecheck'));
    await tester.pumpAndSettle();
    final t = api.topicChats.single;
    expect(t.source, 'datecheck');
    expect(t.note, contains('Planning'));
    expect(find.text('Which date would you suggest instead?'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
