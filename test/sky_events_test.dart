import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/api/sky.dart';
import 'package:astrodaily/features/ask/ask_screen.dart';
import 'package:astrodaily/features/sky/sky_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const me = BirthProfile(id: 'p1', label: 'Me', birthDate: '1990-05-15', birthTime: '10:00', placeName: 'Pune, Maharashtra');

Future<void> pump(WidgetTester tester, {FakeApi? api}) async {
  final a = api ?? FakeApi();
  a.profiles.add(me);
  await pumpApp(tester, api: a, prefs: {'rashi': 4});
}

Future<void> openSky(WidgetTester tester) => tapKey(tester, const ValueKey('sky-entry'));

void main() {
  testWidgets('Today offers the sky ahead with the next event, and opens the page', (tester) async {
    await pump(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('sky-entry')));
    expect(find.textContaining('Venus enters Libra'), findsOneWidget); // the soonest event
    await openSky(tester);
    expect(find.byKey(const ValueKey('sky-page')), findsOneWidget);
    expect(find.byKey(const ValueKey('sky-hero')), findsOneWidget);
    expect(find.byKey(const ValueKey('sky-event-venus')), findsOneWidget);
    expect(analyticsLog.events, contains('sky_open'));
  });

  testWidgets('the filters narrow the list, and a tap shows what it means for you', (tester) async {
    await pump(tester);
    await openSky(tester);

    await tapKey(tester, const ValueKey('sky-filter-moon'));
    expect(find.byKey(const ValueKey('sky-event-full')), findsOneWidget);
    expect(find.byKey(const ValueKey('sky-event-venus')), findsNothing);
    await tapKey(tester, const ValueKey('sky-filter-retro'));
    expect(find.byKey(const ValueKey('sky-event-merc')), findsOneWidget);
    expect(find.byKey(const ValueKey('sky-event-full')), findsNothing);

    await tapKey(tester, const ValueKey('sky-filter-all'));
    await tapKey(tester, const ValueKey('sky-event-venus'));
    expect(find.byKey(const ValueKey('sky-detail')), findsOneWidget);
    expect(find.text('What it means for you'), findsOneWidget);
    expect(find.textContaining('your 6th house'), findsOneWidget);
    expect(find.text('Daily work and health · House 6'), findsOneWidget);
    expect(analyticsLog.events, contains('sky_event_open {kind: ingress}'));
  });

  testWidgets('without a birth profile it says what to add, and shows no house', (tester) async {
    final api = FakeApi()
      ..skyResult = SkyEvents(moonSign: null, events: [
        SkyEvent(id: 'v', kind: 'ingress', planet: 'Venus', when: DateTime.now().toUtc().add(const Duration(days: 3)), sign: 7, signEn: 'Libra', signHi: 'तुला', titleEn: 'Venus enters Libra', titleHi: 'शुक्र तुला में प्रवेश करता है', meaningEn: 'Venus moves into Libra.'),
      ]);
    await pump(tester, api: api);
    await openSky(tester);
    expect(find.byKey(const ValueKey('sky-need-profile')), findsOneWidget);
    expect(find.textContaining('House'), findsNothing);
  });

  test('the big cards are the next full moon, new moon, retrograde turn and sign change, soonest first', () {
    SkyEvent e(String id, String kind, int day, {String? planet}) =>
        SkyEvent(id: id, kind: kind, planet: planet, when: DateTime.utc(2026, 12, day), sign: 1, signEn: 'Aries', signHi: 'मेष', titleEn: id, titleHi: id);
    final picked = heroEvents([
      e('a', 'ingress', 1, planet: 'Mars'),
      e('b', 'full_moon', 2),
      e('c', 'full_moon', 3),
      e('d', 'new_moon', 4),
      e('e', 'retrograde', 5, planet: 'Mercury'),
      e('f', 'ingress', 6, planet: 'Saturn'),
    ]);
    expect(picked.map((x) => x.id), ['b', 'd', 'e', 'f']);
  });

  testWidgets('bottom Ask bar carries planet topic with upcoming events, <= 600 chars, no birth details, and opens Dhruv without sending', (tester) async {
    final api = FakeApi();
    await pump(tester, api: api);
    await openSky(tester);

    expect(find.byKey(const ValueKey('sky')), findsOneWidget);
    expect(tester.getTopLeft(find.byKey(const ValueKey('sky'))).dy, 0);
    expect(find.text('Ask about the sky ahead…'), findsOneWidget);
    expect(find.byKey(const ValueKey('solar-entry')), findsOneWidget);

    await tapKey(tester, const ValueKey('ask-bar'));
    expect(find.byType(AskScreen), findsOneWidget);
    expect(api.chatSent, isEmpty);
    final topic = await sendTopicStarter(tester, api);
    expect(topic.source, 'planet');
    expect(topic.label, 'The sky ahead');
    expect(topic.note, contains('Venus enters Libra'));
    expect(topic.note, contains('Daily work and health'));
    expect(topic.note.runes.length, lessThanOrEqualTo(600));
    for (final secret in ['1990-05-15', '10:00', 'Pune']) {
      expect(topic.note, isNot(contains(secret)));
    }
  });

  testWidgets('event sheet puts meaning before muted date/house, closes first on Ask Dhruv about this, and attaches event note without sending', (tester) async {
    final api = FakeApi();
    await pump(tester, api: api);
    await openSky(tester);

    await tapKey(tester, const ValueKey('sky-event-venus'));
    expect(find.byKey(const ValueKey('sky-detail')), findsOneWidget);

    final meaningY = tester.getTopLeft(find.byKey(const ValueKey('sky-meaning'))).dy;
    final dateY = tester.getTopLeft(find.byKey(const ValueKey('sky-detail-date'))).dy;
    expect(meaningY, lessThan(dateY));

    // Weight audit on sheet: only event title is w800.
    final sheetTexts = tester.widgetList<Text>(
      find.descendant(of: find.byType(BottomSheet), matching: find.byType(Text)),
    );
    expect(
      [for (final t in sheetTexts) if (t.style?.fontWeight == FontWeight.w800) t.data],
      ['Venus enters Libra'],
    );
    expect(
      [for (final t in sheetTexts) if (t.style?.fontWeight == FontWeight.w700) t.data],
      isEmpty,
    );

    await tester.tap(find.byKey(const ValueKey('sky-ask-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sky-detail')), findsNothing); // sheet closed first
    expect(find.byType(AskScreen), findsOneWidget);
    expect(api.chatSent, isEmpty); // opening did not send or use quota

    final topic = await sendTopicStarter(tester, api);
    expect(topic.source, 'planet');
    expect(topic.label, 'Venus enters Libra');
    expect(topic.note, contains('Venus enters Libra'));
    expect(topic.note, contains('Daily work and health · House 6'));
    expect(topic.note, contains('your 6th house'));
    expect(topic.note.runes.length, lessThanOrEqualTo(600));
  });

  for (final lang in ['en', 'hi']) {
    testWidgets('SkyPage keeps w800 only on screen title and has no overflow at 320 px / 200% ($lang)', (tester) async {
      final api = FakeApi()..profiles.add(me);
      await pumpApp(tester, api: api, prefs: {'rashi': 4, 'lang': lang});
      await openSky(tester);

      if (lang == 'en') {
        final pageTexts = tester.widgetList<Text>(
          find.descendant(of: find.byKey(const ValueKey('sky-page')), matching: find.byType(Text)),
        );
        expect(
          [for (final t in pageTexts) if (t.style?.fontWeight == FontWeight.w800) t.data],
          ['The sky ahead'],
        );
        expect(
          [for (final t in pageTexts) if (t.style?.fontWeight == FontWeight.w700) t.data],
          isEmpty,
        );
      } else {
        expect(find.text('आगे के आसमान के बारे में पूछें…'), findsOneWidget);
      }

      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();

      final eventRow = find.byKey(const ValueKey('sky-event-venus'));
      await tester.scrollUntilVisible(
        eventRow,
        180,
        scrollable: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ).last,
      );
      await tester.ensureVisible(eventRow);
      await tester.pumpAndSettle();
      await tester.tap(eventRow);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('sky-ask-button')).hitTestable(), findsOneWidget);
      Navigator.of(tester.element(find.byKey(const ValueKey('sky-detail')))).pop();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
