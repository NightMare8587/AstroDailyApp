import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/i18n/strings.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  test('parses a real API card', () {
    final c = fixtureCard();
    expect(c.rashi, 4);
    expect(c.rashiName!.en, 'Cancer');
    expect(c.score, inInclusiveRange(1, 5));
    expect(c.areas.map((a) => a.key), ['career', 'money', 'relationships', 'health', 'mind']);
    expect(c.dos, isNotEmpty);
    expect(c.dos.first.display, isNotEmpty);
    expect(c.panchang.tithi.en, 'Purnima');
    expect(c.panchang.tithi.hi, 'पूर्णिमा');
  });

  test('time windows show the clock of the place, not the phone', () {
    final w = TimeWindow.fromJson({
      'label': 'Amrit',
      'start': '2025-11-05T07:58:12.767607+05:30',
      'end': '2025-11-05T09:20:20.434130+05:30',
    });
    expect(w.range, '07:58–09:20');
    // a place on another offset still shows its own wall clock
    final london = TimeWindow.fromJson({'label': 'x', 'start': '2025-11-05T07:30:00+00:00', 'end': '2025-11-05T08:30:00+00:00'});
    expect(london.range, '07:30–08:30');
  });

  test('suggestion shows library text when there is some, else the engine reason', () {
    expect(const Suggestion(id: 'a', reason: 'engine', text: 'library').display, 'library');
    expect(const Suggestion(id: 'a', reason: 'engine').display, 'engine');
  });

  test('Named falls back to English when Hindi is missing', () {
    expect(const Named('Leo', '').of('hi'), 'Leo');
    expect(const Named('Leo', 'सिंह').of('hi'), 'सिंह');
  });

  test('rahuKaal prefers Rahu Kaal over other avoid times', () {
    final c = fixtureCard();
    expect(c.rahuKaal, isNotNull);
    expect(c.rahuKaal!.label, 'Rahu Kaal');
  });

  test('rahuKaal is found in Hindi too', () {
    final json = fixtureJson();
    final avoid = (json['windows'] as Map<String, dynamic>)['avoid'] as List;
    final rahu = avoid.firstWhere((w) => (w as Map<String, dynamic>)['label'] == 'Rahu Kaal') as Map<String, dynamic>;
    rahu['label'] = 'राहु काल';
    expect(DayCard.fromJson(json).rahuKaal!.start, '12:04');
  });

  test('there are twelve Moon signs, each with a Hindi name', () {
    expect(moonSigns.length, 12);
    expect(moonSigns.every((m) => m.hi.isNotEmpty), isTrue);
  });

  test('every English UI string has a Hindi value', () {
    expect(Strings.missingHindiKeys(), isEmpty);
  });
}
