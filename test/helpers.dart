import 'dart:convert';
import 'dart:io';

import 'package:astrodaily/app.dart';
import 'package:astrodaily/core/api/api_client.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> fixtureJson() => jsonDecode(File('test/fixtures/rashi_card.json').readAsStringSync()) as Map<String, dynamic>;

DayCard fixtureCard() => DayCard.fromJson(fixtureJson());

class Call {
  Call(this.rashi, this.lang, this.date);
  final int rashi;
  final String lang;
  final DateTime? date;
}

/// An ApiClient that never touches the network.
class FakeApi extends ApiClient {
  FakeApi({this.fail = false, Map<String, dynamic>? json}) : _json = json ?? fixtureJson();
  bool fail;
  final Map<String, dynamic> _json;
  final calls = <Call>[];

  @override
  Future<DayCard> rashiCard({required int rashi, required String lang, DateTime? date}) async {
    calls.add(Call(rashi, lang, date));
    if (fail) throw ApiException('network');
    final j = Map<String, dynamic>.from(_json);
    j['subject'] = {
      'type': 'rashi',
      'rashi': rashi,
      'rashi_name': {'en': moonSigns[rashi - 1].en, 'hi': moonSigns[rashi - 1].hi},
      'profile_id': null,
    };
    return DayCard.fromJson(j);
  }
}

Future<FakeApi> pumpApp(WidgetTester tester, {Map<String, Object> prefs = const {}, FakeApi? api}) async {
  await initializeDateFormatting();
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final fake = api ?? FakeApi();
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [sharedPreferencesProvider.overrideWithValue(sp), apiClientProvider.overrideWithValue(fake)],
    child: const AstroDailyApp(),
  ));
  await tester.pumpAndSettle();
  return fake;
}
