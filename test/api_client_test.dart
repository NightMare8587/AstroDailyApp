import 'dart:convert';
import 'dart:io';

import 'package:astrodaily/core/api/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Tests the real ApiClient (URL building and error mapping) against a mock HTTP layer, no network.
void main() {
  final card = File('test/fixtures/rashi_card.json').readAsStringSync();
  late List<Uri> seen;

  ApiClient clientFor(http.Response Function(http.Request) handler) {
    seen = [];
    return ApiClient(
      baseUrl: 'https://api.test',
      client: MockClient((req) async {
        seen.add(req.url);
        return handler(req);
      }),
    );
  }

  test('rashiCard asks for the right URL: sign, language, date and place', () async {
    final api = clientFor((_) => http.Response.bytes(utf8.encode(card), 200));
    final c = await api.rashiCard(rashi: 4, lang: 'hi', date: DateTime(2026, 1, 9), placeId: 1259229);
    expect(c.rashi, 4);
    final u = seen.single;
    expect(u.path, '/v1/horoscope/rashi/4');
    expect(u.queryParameters, {'lang': 'hi', 'date': '2026-01-09', 'place_id': '1259229'});
  });

  test('rashiCard leaves out date and place when none is chosen', () async {
    final api = clientFor((_) => http.Response.bytes(utf8.encode(card), 200));
    await api.rashiCard(rashi: 12, lang: 'en');
    expect(seen.single.queryParameters, {'lang': 'en'});
  });

  test('searchPlaces sends the text (Hindi too) and a limit', () async {
    final api = clientFor((_) => http.Response.bytes(
        utf8.encode(jsonEncode({'results': [{'id': 1, 'name': 'Pune', 'name_hi': 'पुणे', 'state': 'Maharashtra', 'district': null}]})),
        200));
    final r = await api.searchPlaces('पुणे', limit: 5);
    expect(r.single.nameHi, 'पुणे');
    expect(seen.single.path, '/v1/places/search');
    expect(seen.single.queryParameters, {'q': 'पुणे', 'limit': '5'});
  });

  test('server errors, bad bodies and network failures become ApiException', () async {
    var api = clientFor((_) => http.Response('nope', 429));
    await expectLater(api.rashiCard(rashi: 1, lang: 'en'), throwsA(isA<ApiException>().having((e) => e.status, 'status', 429)));
    await expectLater(api.searchPlaces('pu'), throwsA(isA<ApiException>()));

    api = clientFor((_) => http.Response('not json', 200));
    await expectLater(api.rashiCard(rashi: 1, lang: 'en'), throwsA(isA<ApiException>()));
    api = clientFor((_) => http.Response('{"results": 5}', 200));
    await expectLater(api.searchPlaces('pu'), throwsA(isA<ApiException>()));
    api = clientFor((_) => http.Response('{"unexpected": true}', 200));
    await expectLater(api.rashiCard(rashi: 1, lang: 'en'), throwsA(isA<ApiException>()));

    final broken = ApiClient(baseUrl: 'https://api.test', client: MockClient((_) async => throw const SocketException('down')));
    await expectLater(broken.rashiCard(rashi: 1, lang: 'en'), throwsA(isA<ApiException>()));
    await expectLater(broken.searchPlaces('pu'), throwsA(isA<ApiException>()));
  });
}
