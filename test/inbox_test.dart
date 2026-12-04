import 'package:astrodaily/core/api/inbox.dart';
import 'package:astrodaily/core/push/push_service.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

Finder k(String key) => find.byKey(ValueKey(key));

InboxItem msg(int id, String title, {String? action, bool read = false, DateTime? at}) =>
    InboxItem(id: id, title: title, body: 'Body of $title', action: action, at: at ?? DateTime.now(), read: read);

void main() {
  testWidgets('the bell is on Today for a signed-in person, with a dot only while something is unread', (tester) async {
    final api = FakeApi()..inboxItems = [msg(1, 'Full Moon today')];
    await pumpApp(tester, api: api, prefs: {'rashi': 4});
    expect(k('open-inbox'), findsOneWidget);
    expect(find.byType(Badge), findsOneWidget);
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('no dot when everything was read', (tester) async {
    final api = FakeApi()..inboxItems = [msg(1, 'Full Moon today', read: true)];
    await pumpApp(tester, api: api, prefs: {'rashi': 4});
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('opening it lists the messages newest first and marks them read', (tester) async {
    final api = FakeApi()..inboxItems = [msg(2, 'Tomorrow at a glance', action: 'calendar'), msg(1, 'Full Moon today', action: 'today', read: true)];
    await pumpApp(tester, api: api, prefs: {'rashi': 4});
    await tester.tap(k('open-inbox'));
    await tester.pumpAndSettle();
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Tomorrow at a glance'), findsOneWidget);
    expect(find.text('Body of Full Moon today'), findsOneWidget);
    expect(api.markedRead, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('nothing to read says so, and does not call the server to mark anything', (tester) async {
    final api = FakeApi();
    await pumpApp(tester, api: api, prefs: {'rashi': 4});
    await tester.tap(k('open-inbox'));
    await tester.pumpAndSettle();
    expect(k('inbox-empty'), findsOneWidget);
    expect(api.markedRead, 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a server failure shows an empty bell, not an error', (tester) async {
    final api = FakeApi()..inboxFail = true;
    await pumpApp(tester, api: api, prefs: {'rashi': 4});
    await tester.tap(k('open-inbox'));
    await tester.pumpAndSettle();
    expect(k('inbox-empty'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tapping a message goes where the notification pointed', (tester) async {
    final api = FakeApi()..inboxItems = [msg(1, 'Planet change', action: 'sky')];
    await pumpApp(tester, api: api, prefs: {'rashi': 4});
    await tester.tap(k('open-inbox'));
    await tester.pumpAndSettle();
    await tester.tap(k('inbox-1'));
    await tester.pumpAndSettle();
    expect(find.text('The sky ahead'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a message that arrives while the app is open updates the dot', (tester) async {
    final push = FakePush();
    final api = FakeApi();
    await pumpApp(tester, api: api, prefs: {'rashi': 4}, overrides: [pushServiceProvider.overrideWithValue(push)]);
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isFalse);
    api.inboxItems = [msg(1, 'Full Moon today')];
    push.arrived.add(const ForegroundPush(title: 'Full Moon today', body: 'Body', action: 'today'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isTrue);
    await tester.pumpWidget(const SizedBox());
  });
}
