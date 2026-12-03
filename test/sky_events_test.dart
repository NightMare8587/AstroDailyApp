import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/api/sky.dart';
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
}
