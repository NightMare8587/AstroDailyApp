import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
import 'models.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.status});
  final String message;
  final int? status;
  @override
  String toString() => 'ApiException($status): $message';
}

/// The only place that knows URLs. Screens depend on this type so tests can swap in a fake.
class ApiClient {
  ApiClient({http.Client? client, String? baseUrl})
      : _http = client ?? http.Client(),
        _base = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _http;
  final String _base;

  Future<DayCard> rashiCard({required int rashi, required String lang, DateTime? date, int? placeId}) async {
    final q = <String, String>{'lang': lang};
    if (placeId != null) q['place_id'] = '$placeId';
    if (date != null) {
      final m = date.month.toString().padLeft(2, '0');
      final d = date.day.toString().padLeft(2, '0');
      q['date'] = '${date.year}-$m-$d';
    }
    final json = await _getJson(Uri.parse('$_base/v1/horoscope/rashi/$rashi').replace(queryParameters: q));
    try {
      return DayCard.fromJson(json);
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// Place search for the home-city picker. Needs at least two characters (the server enforces it too).
  Future<List<Place>> searchPlaces(String query, {int limit = 8}) async {
    final json = await _getJson(
      Uri.parse('$_base/v1/places/search').replace(queryParameters: {'q': query, 'limit': '$limit'}),
    );
    try {
      return (json['results'] as List).map((e) => Place.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    final http.Response r;
    try {
      r = await _http.get(uri).timeout(const Duration(seconds: 20));
    } catch (_) {
      throw ApiException('network');
    }
    if (r.statusCode != 200) throw ApiException('status', status: r.statusCode);
    try {
      return jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw ApiException('bad response', status: r.statusCode);
    }
  }
}
