import 'package:astrodaily/core/state/providers.dart';
import 'package:astrodaily/features/worship/worship_data.dart';
import 'package:astrodaily/features/worship/worship_facts.dart';
import 'package:astrodaily/features/worship/worship_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

Finder k(String key) => find.byKey(ValueKey(key));

Future<void> openPage(WidgetTester tester, DateTime day, {FakeApi? api, FakePush? push, Map<String, Object> prefs = const {'rashi': 4}}) async {
  await pumpApp(tester, api: api, prefs: prefs, overrides: [if (push != null) pushServiceProvider.overrideWithValue(push)]);
  tester.view.physicalSize = const Size(1080, 4200); // tall enough that the whole page is built
  addTearDown(tester.view.resetPhysicalSize);
  tester.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute(builder: (_) => WorshipPage(now: day)));
  await tester.pumpAndSettle();
}

void main() {
  test('every weekday has its deity, a mantra, a meaning, a colour and an offering, in both languages', () {
    expect(Worship.all.length, 7);
    expect([for (final w in Worship.all) w.weekday], [1, 2, 3, 4, 5, 6, 7]);
    expect([for (final w in Worship.all) w.deityEn], ['Shiva', 'Hanuman', 'Ganesha', 'Vishnu', 'Lakshmi', 'Shani', 'Surya']);
    for (final w in Worship.all) {
      for (final t in [w.mantra, w.roman, w.meaningEn, w.meaningHi, w.colourEn, w.colourHi, w.offeringEn, w.offeringHi, w.deityHi, w.dayHi]) {
        expect(t.trim(), isNotEmpty);
      }
      expect(w.mantra, startsWith('ॐ'));
    }
    expect(Worship.of(DateTime(2025, 11, 4)).deityEn, 'Hanuman'); // a Tuesday
    expect(Worship.of(DateTime(2025, 11, 9)).deityEn, 'Surya'); // a Sunday
  });

  testWidgets("a Tuesday is Hanuman's day: the mantra, meaning, colour and offering", (tester) async {
    await openPage(tester, DateTime(2025, 11, 4));
    expect(find.text('Tuesday'), findsOneWidget);
    expect(find.text('Hanuman'), findsOneWidget);
    expect(find.text('ॐ हनुमते नमः'), findsOneWidget);
    expect(find.text('Om Hanumate Namah'), findsOneWidget);
    expect(find.text('Red or saffron'), findsOneWidget);
    expect(find.textContaining('Traditions differ'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Hindi shows the day and the deity in Hindi', (tester) async {
    await openPage(tester, DateTime(2025, 11, 4), prefs: {'rashi': 4, 'lang': 'hi'});
    expect(find.text('मंगलवार'), findsOneWidget);
    expect(find.text('हनुमान जी'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the japa counter counts to 108, stops there, and can start again', (tester) async {
    await openPage(tester, DateTime(2025, 11, 4));
    expect(find.text('0'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tester.tap(k('japa-tap'));
      await tester.pump();
    }
    expect(find.text('3'), findsOneWidget);
    for (var i = 0; i < 120; i++) {
      await tester.tap(k('japa-tap'));
    }
    await tester.pump();
    expect(find.text('108'), findsOneWidget);
    expect(find.text('108 done'), findsOneWidget);
    await tester.tap(k('japa-reset'));
    await tester.pump();
    expect(find.text('0'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the count is kept for the day and does not carry to another day', (tester) async {
    await openPage(tester, DateTime(2025, 11, 4));
    for (var i = 0; i < 5; i++) {
      await tester.tap(k('japa-tap'));
    }
    await tester.pump();
    expect(find.text('5'), findsOneWidget);
    // open the same day again: the count is still there
    tester.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute(builder: (_) => WorshipPage(now: DateTime(2025, 11, 4))));
    await tester.pumpAndSettle();
    expect(find.text('5'), findsWidgets);
    // another day starts at 0
    tester.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute(builder: (_) => WorshipPage(now: DateTime(2025, 11, 5))));
    await tester.pumpAndSettle();
    expect(find.text('Wednesday'), findsOneWidget);
    expect(find.text('0'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the reminder switch is off by default and turns on through the server', (tester) async {
    final push = FakePush();
    final api = FakeApi();
    await openPage(tester, DateTime(2025, 11, 4), api: api, push: push);
    await tester.scrollUntilVisible(k('worship-reminder'), 200, scrollable: find.descendant(of: find.byType(WorshipPage), matching: find.byType(Scrollable)).first);
    await tester.pump();
    expect(tester.widget<Switch>(k('worship-reminder')).value, isFalse);
    await tester.tap(k('worship-reminder'));
    await tester.pumpAndSettle();
    expect(api.worshipOnFlag, isTrue);
    expect(api.registeredTokens, [FakePush.token]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("Today has the worship card for today only, and it opens the page", (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4});
    expect(k('worship-card'), findsOneWidget);
    await tapKey(tester, const ValueKey('worship-card')); // it sits lower on the page now: scroll to it first
    expect(k('worship-mantra'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the push action "worship" opens the worship screen', (tester) async {
    final push = FakePush();
    await pumpApp(tester, prefs: {'rashi': 4}, overrides: [pushServiceProvider.overrideWithValue(push)]);
    push.tapped.add('worship');
    await tester.pumpAndSettle();
    expect(find.byType(WorshipPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  test('every weekday has three facts that say where they come from, in both languages', () {
    for (final w in Worship.all) {
      expect(w.facts.length, 3, reason: w.dayEn);
      for (final f in w.facts) {
        expect(f.en.trim().length, greaterThan(20));
        expect(f.hi.trim().length, greaterThan(20));
        expect(f.kind.label('en'), isNotEmpty);
        expect(f.kind.label('hi'), isNotEmpty);
      }
    }
    // a few that are easy to get wrong
    expect(Worship.of(DateTime(2025, 11, 4)).facts.first.en, contains('Tulsidas')); // Tuesday
    expect(Worship.of(DateTime(2025, 11, 8)).facts.first.kind, FactKind.astronomy); // Saturday
  });

  testWidgets('the page shows the day\'s facts with their source, the glow and a readable note', (tester) async {
    await openPage(tester, DateTime(2025, 11, 4)); // Tuesday
    expect(find.text('DID YOU KNOW?'), findsOneWidget);
    expect(find.textContaining('Tulsidas'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
    expect(k('worship-aura'), findsOneWidget);
    expect(k('worship-note'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the facts are in Hindi for a Hindi reader', (tester) async {
    await openPage(tester, DateTime(2025, 11, 4), prefs: {'rashi': 4, 'lang': 'hi'});
    expect(find.text('क्या आप जानते हैं?'.toUpperCase()), findsOneWidget);
    expect(find.textContaining('तुलसीदास'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
