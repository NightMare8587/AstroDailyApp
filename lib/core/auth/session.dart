import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../api/api_client.dart';
import 'token_store.dart';

/// Holds the signed-in tokens and makes authenticated requests.
///
/// Refresh tokens rotate, and showing the server one that was already used revokes every session of the account.
/// So there is exactly ONE refresh in flight at a time: requests that find an expired token while a refresh is
/// running wait for it instead of starting their own.
class Session {
  Session({required this.store, required this.client, required this.baseUrl, this.onSignedOut});

  final TokenStore store;
  final http.Client client;
  final String baseUrl;

  /// Called when the server no longer accepts our refresh token (signed out elsewhere, expired, revoked).
  final void Function()? onSignedOut;

  StoredSession? _tokens;
  Future<void>? _refreshing;
  static const _skew = Duration(seconds: 30);

  bool get hasTokens => _tokens != null;
  Map<String, dynamic>? get cachedUser => _tokens?.userJson;

  Future<void> load() async => _tokens = await store.read();

  Future<void> setTokens({required String access, required String refresh, required int expiresInSeconds, Map<String, dynamic>? user}) async {
    _tokens = StoredSession(
      accessToken: access,
      refreshToken: refresh,
      accessExpiresAt: DateTime.now().toUtc().add(Duration(seconds: expiresInSeconds)),
      userJson: user ?? _tokens?.userJson,
    );
    await store.write(_tokens!);
  }

  Future<void> cacheUser(Map<String, dynamic> user) async {
    final t = _tokens;
    if (t == null) return;
    _tokens = t.copyWith(userJson: user);
    await store.write(_tokens!);
  }

  Future<void> clear() async {
    _tokens = null;
    await store.clear();
  }

  String? get refreshToken => _tokens?.refreshToken;

  /// An authenticated request. Refreshes first when the access token is about to expire, and once more if the
  /// server still answers 401. Throws ApiException(status: 401) when signed out.
  Future<http.Response> send(String method, String path, {Map<String, String>? query, Object? body}) async {
    if (_tokens == null) throw ApiException('signed out', status: 401);
    if (_tokens!.accessExpiresAt.isBefore(DateTime.now().toUtc().add(_skew))) await _refresh();
    var (r, used) = await _once(method, path, query, body);
    if (r.statusCode == 401) {
      await _refresh(staleAccess: used); // `used` belongs to this request alone, so concurrent calls cannot mix up
      (r, used) = await _once(method, path, query, body);
      if (r.statusCode == 401) {
        await _dropSession();
        throw ApiException('signed out', status: 401);
      }
    }
    return r;
  }

  /// Like [send], but hands back the response as it arrives (for answers that are written word by word). Only the wait
  /// for the first byte is limited here; the caller limits the gaps between pieces.
  Future<http.StreamedResponse> sendStream(String method, String path, {Object? body}) async {
    if (_tokens == null) throw ApiException('signed out', status: 401);
    if (_tokens!.accessExpiresAt.isBefore(DateTime.now().toUtc().add(_skew))) await _refresh();
    var (r, used) = await _onceStream(method, path, body);
    if (r.statusCode == 401) {
      await _refresh(staleAccess: used);
      (r, used) = await _onceStream(method, path, body);
      if (r.statusCode == 401) {
        await _dropSession();
        throw ApiException('signed out', status: 401);
      }
    }
    return r;
  }

  Future<(http.StreamedResponse, String)> _onceStream(String method, String path, Object? body) async {
    final t = _tokens;
    if (t == null) throw ApiException('signed out', status: 401);
    try {
      final req = http.Request(method, Uri.parse('$baseUrl$path'))
        ..headers.addAll({'Authorization': 'Bearer ${t.accessToken}', 'Accept': 'text/event-stream', if (body != null) 'Content-Type': 'application/json'});
      if (body != null) req.body = jsonEncode(body);
      return (await client.send(req).timeout(const Duration(seconds: 40)), t.accessToken);
    } catch (_) {
      throw ApiException('network');
    }
  }

  Future<(http.Response, String)> _once(String method, String path, Map<String, String>? query, Object? body) async {
    final t = _tokens;
    if (t == null) throw ApiException('signed out', status: 401);
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: query);
    final headers = {'Authorization': 'Bearer ${t.accessToken}', if (body != null) 'Content-Type': 'application/json'};
    final encoded = body == null ? null : jsonEncode(body);
    try {
      final req = http.Request(method, uri)..headers.addAll(headers);
      if (encoded != null) req.body = encoded;
      final streamed = await client.send(req).timeout(const Duration(seconds: 30));
      return (await http.Response.fromStream(streamed), t.accessToken);
    } catch (_) {
      throw ApiException('network');
    }
  }

  /// One refresh at a time. [staleAccess] is the access token the failed request used: if another request already
  /// replaced it while we waited, there is nothing left to do.
  Future<void> _refresh({String? staleAccess}) {
    final running = _refreshing;
    if (running != null) return running;
    if (staleAccess != null && _tokens != null && _tokens!.accessToken != staleAccess) return Future.value();
    final f = _doRefresh().whenComplete(() => _refreshing = null);
    _refreshing = f;
    return f;
  }

  Future<void> _doRefresh() async {
    final current = _tokens;
    if (current == null) throw ApiException('signed out', status: 401);
    final http.Response r;
    try {
      r = await client
          .post(Uri.parse('$baseUrl/v1/auth/refresh'),
              headers: {'Content-Type': 'application/json'}, body: jsonEncode({'refresh_token': current.refreshToken}))
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      throw ApiException('network'); // no connection is not a reason to sign anyone out
    }
    if (r.statusCode == 401 || r.statusCode == 403) {
      await _dropSession();
      throw ApiException('signed out', status: 401);
    }
    if (r.statusCode != 200) throw ApiException('status', status: r.statusCode);
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    await setTokens(
      access: j['access_token'] as String,
      refresh: j['refresh_token'] as String,
      expiresInSeconds: j['expires_in'] as int,
      user: j['user'] as Map<String, dynamic>?,
    );
  }

  Future<void> _dropSession() async {
    final had = _tokens != null;
    await clear();
    if (had) onSignedOut?.call();
  }
}
