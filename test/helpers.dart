import 'dart:async';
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
  Call(this.rashi, this.lang, this.date, this.placeId);
  final int rashi;
  final String lang;
  final DateTime? date;
  final int? placeId;
}

const pune = Place(id: 1259229, name: 'Pune', nameHi: 'पुणे', state: 'Maharashtra', district: 'Pune Division');
const punaura = Place(id: 2, name: 'Punaura', state: 'Bihar', district: 'Gaya');
const delhi = Place(id: 1273294, name: 'Delhi', nameHi: 'दिल्ली', state: 'Delhi', district: 'Central Delhi');
const allPlaces = [pune, punaura, delhi];

/// An ApiClient that never touches the network.
class FakeApi extends ApiClient {
  FakeApi({this.fail = false, Map<String, dynamic>? json}) : _json = json ?? fixtureJson();
  bool fail;
  final Map<String, dynamic> _json;
  final calls = <Call>[];

  // place search
  final searches = <String>[];
  bool searchFail = false;
  final held = <String, Completer<List<Place>>>{}; // queries answered only when the test says so

  @override
  Future<List<Place>> searchPlaces(String query, {int limit = 8}) async {
    searches.add(query);
    if (held.containsKey(query)) return held[query]!.future;
    if (searchFail) throw ApiException('network');
    final q = query.toLowerCase();
    return allPlaces.where((p) => p.name.toLowerCase().startsWith(q) || (p.nameHi ?? '').startsWith(query)).toList();
  }

  @override
  Future<DayCard> rashiCard({required int rashi, required String lang, DateTime? date, int? placeId}) async {
    calls.add(Call(rashi, lang, date, placeId));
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
  // Most tests are not about onboarding, so by default the city question counts as answered.
  SharedPreferences.setMockInitialValues({'city_asked': true, ...prefs});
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
