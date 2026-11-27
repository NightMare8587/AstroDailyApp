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

  Future<DayCard> rashiCard({required int rashi, required String lang, DateTime? date}) async {
    final q = <String, String>{'lang': lang};
    if (date != null) {
      final m = date.month.toString().padLeft(2, '0');
      final d = date.day.toString().padLeft(2, '0');
      q['date'] = '${date.year}-$m-$d';
    }
    final uri = Uri.parse('$_base/v1/horoscope/rashi/$rashi').replace(queryParameters: q);
    final http.Response r;
    try {
      r = await _http.get(uri).timeout(const Duration(seconds: 20));
    } catch (_) {
      throw ApiException('network');
    }
    if (r.statusCode != 200) throw ApiException('status', status: r.statusCode);
    try {
      return DayCard.fromJson(jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>);
    } catch (_) {
      throw ApiException('bad response', status: r.statusCode);
    }
  }
}
