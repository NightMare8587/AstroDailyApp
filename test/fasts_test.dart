import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/api/fasts.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

Finder _k(String key) => find.byKey(ValueKey(key));

void main() {
  test('FastsSchedule parses parana, pradosh_kaal, moonrise and early-end parana', () {
    final schedule = FastsSchedule.fromJson({
      'kept': ['ekadashi'],
      'timezone': 'Asia/Kolkata',
      'place': {'id': 1273294, 'name': 'Delhi', 'name_hi': 'दिल्ली'},
      'fasts': [
        {
          'kind': 'ekadashi',
          'date': '2026-01-14',
          'name': {'en': 'Krishna Ekadashi', 'hi': 'कृष्ण एकादशी'},
          'paksha': 'krishna',
          'parana': {
            'date': '2026-01-15',
            'start': '2026-01-15T07:15:00+05:30',
            'end': '2026-01-15T09:21:00+05:30',
          },
          'moonrise': null,
          'pradosh_kaal': null,
        },
        {
          'kind': 'ekadashi',
          'date': '2027-01-19',
          'name': {'en': 'Shukla Ekadashi', 'hi': 'शुक्ल एकादशी'},
          'paksha': 'shukla',
          'parana': {
            'date': '2027-01-20',
            'start': '2027-01-20T07:14:00+05:30',
            'end': null,
          },
          'moonrise': null,
          'pradosh_kaal': null,
        },
        {
          'kind': 'pradosh',
          'date': '2026-01-16',
          'name': {'en': 'Krishna Pradosh', 'hi': 'कृष्ण प्रदोष'},
          'paksha': 'krishna',
          'parana': null,
          'moonrise': null,
          'pradosh_kaal': {
            'start': '2026-01-16T17:46:00+05:30',
            'end': '2026-01-16T20:28:00+05:30',
          },
        },
        {
          'kind': 'sankashti',
          'date': '2026-02-05',
          'name': {'en': 'Sankashti Chaturthi', 'hi': 'संकष्टी चतुर्थी'},
          'paksha': 'krishna',
          'parana': null,
          'moonrise': '2026-02-05T21:39:00+05:30',
          'pradosh_kaal': null,
        },
      ],
    });

    expect(schedule.kept, ['ekadashi']);
    expect(schedule.place?.name, 'Delhi');
    expect(schedule.fasts[0].parana!.start, '07:15');
    expect(schedule.fasts[0].parana!.end, '09:21');
    expect(schedule.fasts[1].parana!.end, isNull);
    expect(schedule.fasts[2].pradoshKaal!.start, '17:46');
    expect(schedule.fasts[2].pradoshKaal!.end, '20:28');
    expect(schedule.fasts[3].moonrise, '21:39');
  });

  testWidgets('free user can open Fasts helper from Calendar, pick fasts, and see home-city timings & tradition note', (tester) async {
    final api = FakeApi()
      ..sub = const Subscription(premium: false)
      ..profiles.add(const BirthProfile(
        id: 'p1',
        label: 'Me',
        birthDate: '1995-03-10',
        birthTime: '08:00',
        placeName: 'Delhi',
      ));
    await pumpApp(tester, api: api, prefs: {'rashi': 4});
    tester.view.physicalSize = const Size(1080, 3600);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.tap(_k('open-calendar'));
    await tester.pumpAndSettle();
    await tester.tap(_k('open-fasts'));
    await tester.pumpAndSettle();

    expect(_k('fast-pick-ekadashi'), findsOneWidget);
    expect(_k('fast-pick-pradosh'), findsOneWidget);
    expect(_k('fast-pick-sankashti'), findsOneWidget);
    expect(_k('fast-pick-purnima'), findsOneWidget);

    expect(find.textContaining('07:15\u2060–\u206009:21'), findsOneWidget);
    expect(find.textContaining('17:46\u2060–\u206020:28'), findsOneWidget);
    expect(find.textContaining('21:39'), findsOneWidget);
    expect(find.textContaining('17:31'), findsOneWidget);
    expect(_k('fasts-tradition-note'), findsOneWidget);
    expect(find.textContaining('vary by tradition and local panchang'), findsOneWidget);

    // Pick Ekadashi and Sankashti -> list filters to kept fasts and persists
    await tester.tap(_k('fast-pick-ekadashi'));
    await tester.pumpAndSettle();
    await tester.tap(_k('fast-pick-sankashti'));
    await tester.pumpAndSettle();

    expect(api.keptFasts, ['ekadashi', 'sankashti']);
    expect(_k('fast-card-ekadashi-2026-01-14'), findsOneWidget);
    expect(_k('fast-card-sankashti-2026-02-05'), findsOneWidget);
    expect(_k('fast-card-pradosh-2026-01-16'), findsNothing);
    expect(_k('fast-card-purnima-2026-02-01'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Fasts helper shows Hindi copy with no English leakage', (tester) async {
    final api = FakeApi()
      ..keptFasts = ['ekadashi']
      ..profiles.add(const BirthProfile(
        id: 'p1',
        label: 'Me',
        birthDate: '1995-03-10',
        birthTime: '08:00',
        placeName: 'Delhi',
      ));
    await pumpApp(tester, api: api, prefs: {'rashi': 4, 'lang': 'hi'});
    tester.view.physicalSize = const Size(1080, 3600);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.tap(_k('open-calendar'));
    await tester.pumpAndSettle();
    await tester.tap(_k('open-fasts'));
    await tester.pumpAndSettle();

    expect(find.text('व्रत और रिमाइंडर'), findsOneWidget);
    expect(find.textContaining('पारण'), findsOneWidget);
    expect(find.textContaining('स्थानीय पंचांग'), findsOneWidget);
    expect(find.textContaining('Parana'), findsNothing);
    expect(find.textContaining('vary by tradition'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
