import 'package:astrodaily/core/i18n/friendly_date.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async => initializeDateFormatting());

  test('chat topic dates are friendly in English and Hindi', () {
    expect(friendlyDate('2026-12-25', 'en'), '25 Dec');
    expect(friendlyDate('2026-12-25', 'hi'), '25 दिस॰');
    expect(friendlyDate('2025-11-05', 'en'), '5 Nov');
    expect(friendlyDate('not a date', 'en'), 'not a date');
  });
}
