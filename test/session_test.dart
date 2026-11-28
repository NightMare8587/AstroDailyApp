import 'dart:convert';

import 'package:astrodaily/core/api/api_client.dart';
import 'package:astrodaily/core/auth/session.dart';
import 'package:astrodaily/core/auth/token_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// A tiny fake server: access tokens "A1", "A2", ... and refresh tokens "R1", "R2", ... Only the newest of each works.
class FakeServer {
  int generation = 1;
  final log = <String>[]; // "GET /v1/me with A1", "refresh R1"
  int refreshCalls = 0;
  bool refreshFails = false; // 401 from /refresh
  bool refreshOffline = false;
  bool rejectAllAccess = false; // even a fresh access token gets 401
  Duration refreshDelay = Duration.zero;

  String get access => 'A$generation';
  String get refresh => 'R$generation';

  Future<http.Response> handle(http.Request req) async {
    if (req.url.path == '/v1/auth/refresh') {
      final sent = (jsonDecode(req.body) as Map)['refresh_token'];
      log.add('refresh $sent');
      refreshCalls++;
      if (refreshOffline) throw http.ClientException('offline');
      await Future<void>.delayed(refreshDelay);
      if (refreshFails || sent != refresh) return http.Response('{"detail":"nope"}', 401);
      generation++;
      return http.Response(jsonEncode({'access_token': access, 'refresh_token': refresh, 'expires_in': 900, 'token_type': 'bearer', 'user': null}), 200);
    }
    final bearer = req.headers['Authorization'];
    log.add('${req.method} ${req.url.path} with ${bearer?.replaceFirst('Bearer ', '')}');
    if (rejectAllAccess || bearer != 'Bearer $access') return http.Response('{"detail":"expired"}', 401);
    return http.Response('{"ok":true}', 200);
  }
}

Future<(Session, FakeServer, MemoryTokenStore, List<int>)> make({
  Duration accessLife = const Duration(minutes: 15),
  bool seeded = true,
}) async {
  final server = FakeServer();
  final store = MemoryTokenStore();
  final signedOut = <int>[];
  final s = Session(
    store: store,
    client: MockClient(server.handle),
    baseUrl: 'https://api.test',
    onSignedOut: () => signedOut.add(1),
  );
  if (seeded) await s.setTokens(access: 'A1', refresh: 'R1', expiresInSeconds: accessLife.inSeconds);
  return (s, server, store, signedOut);
}

void main() {
  test('sends the bearer token, no refresh needed', () async {
    final (s, srv, _, _) = await make();
    final r = await s.send('GET', '/v1/me');
    expect(r.statusCode, 200);
    expect(srv.log, ['GET /v1/me with A1']);
  });

  test('signed out: throws 401 without touching the network', () async {
    final (s, srv, _, _) = await make(seeded: false);
    await expectLater(s.send('GET', '/v1/me'), throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)));
    expect(srv.log, isEmpty);
  });

  test('an access token about to expire is refreshed BEFORE the request', () async {
    final (s, srv, store, _) = await make(accessLife: const Duration(seconds: 10));
    await s.send('GET', '/v1/me');
    expect(srv.log, ['refresh R1', 'GET /v1/me with A2']);
    expect((await store.read())!.accessToken, 'A2'); // the new pair is saved
    expect((await store.read())!.refreshToken, 'R2');
  });

  test('a 401 triggers one refresh and one retry', () async {
    final log = <String>[];
    final s = Session(
      store: MemoryTokenStore(),
      client: MockClient((req) async {
        if (req.url.path == '/v1/auth/refresh') {
          log.add('refresh');
          return http.Response(jsonEncode({'access_token': 'NEW', 'refresh_token': 'R2', 'expires_in': 900, 'token_type': 'bearer', 'user': null}), 200);
        }
        final b = req.headers['Authorization'];
        log.add('GET with $b');
        return b == 'Bearer NEW' ? http.Response('{}', 200) : http.Response('{}', 401);
      }),
      baseUrl: 'https://api.test',
    );
    await s.setTokens(access: 'STALE', refresh: 'R1', expiresInSeconds: 900); // looks valid, server disagrees
    final r = await s.send('GET', '/v1/me');
    expect(r.statusCode, 200);
    expect(log, ['GET with Bearer STALE', 'refresh', 'GET with Bearer NEW']);
  });

  test('many requests at once with an expired token cause exactly ONE refresh', () async {
    final (s, srv, _, signedOut) = await make(accessLife: const Duration(seconds: 5));
    srv.refreshDelay = const Duration(milliseconds: 50);
    final results = await Future.wait([for (var i = 0; i < 6; i++) s.send('GET', '/v1/p$i')]);
    expect(results.every((r) => r.statusCode == 200), isTrue);
    expect(srv.refreshCalls, 1, reason: 'a second refresh would present a used token and revoke the whole account');
    expect(signedOut, isEmpty);
  });

  test('requests that all get a 401 together also share one refresh', () async {
    var refreshCalls = 0;
    final signedOut = <int>[];
    final s = Session(
      store: MemoryTokenStore(),
      client: MockClient((req) async {
        if (req.url.path == '/v1/auth/refresh') {
          refreshCalls++;
          await Future<void>.delayed(const Duration(milliseconds: 40));
          return http.Response(jsonEncode({'access_token': 'NEW', 'refresh_token': 'R2', 'expires_in': 900, 'token_type': 'bearer', 'user': null}), 200);
        }
        return req.headers['Authorization'] == 'Bearer NEW' ? http.Response('{}', 200) : http.Response('{}', 401);
      }),
      baseUrl: 'https://api.test',
      onSignedOut: () => signedOut.add(1),
    );
    await s.setTokens(access: 'STALE', refresh: 'R1', expiresInSeconds: 900);
    final results = await Future.wait([for (var i = 0; i < 5; i++) s.send('GET', '/v1/p$i')]);
    expect(results.map((r) => r.statusCode), everyElement(200));
    expect(refreshCalls, 1);
    expect(signedOut, isEmpty);
  });

  test('refresh refused (401): signed out, tokens wiped, callback fired once', () async {
    final (s, srv, store, signedOut) = await make(accessLife: const Duration(seconds: 5));
    srv.refreshFails = true;
    await expectLater(s.send('GET', '/v1/me'), throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)));
    expect(s.hasTokens, isFalse);
    expect(await store.read(), isNull);
    expect(signedOut.length, 1);
    // a second call does not fire the callback again
    await expectLater(s.send('GET', '/v1/me'), throwsA(isA<ApiException>()));
    expect(signedOut.length, 1);
  });

  test('no connection during refresh does NOT sign anyone out', () async {
    final (s, srv, store, signedOut) = await make(accessLife: const Duration(seconds: 5));
    srv.refreshOffline = true;
    await expectLater(s.send('GET', '/v1/me'), throwsA(isA<ApiException>().having((e) => e.message, 'message', 'network')));
    expect(s.hasTokens, isTrue);
    expect((await store.read())!.refreshToken, 'R1');
    expect(signedOut, isEmpty);
    // back online, it works again
    srv.refreshOffline = false;
    expect((await s.send('GET', '/v1/me')).statusCode, 200);
  });

  test('still 401 after a good refresh: the session is dropped, not retried forever', () async {
    final (s, srv, _, signedOut) = await make();
    srv.rejectAllAccess = true;
    await expectLater(s.send('GET', '/v1/me'), throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)));
    expect(srv.refreshCalls, 1);
    expect(s.hasTokens, isFalse);
    expect(signedOut.length, 1);
  });

  test('a request body is JSON and survives the retry', () async {
    final bodies = <String>[];
    var first = true;
    final s = Session(
      store: MemoryTokenStore(),
      client: MockClient((req) async {
        if (req.url.path == '/v1/auth/refresh') {
          return http.Response(jsonEncode({'access_token': 'B', 'refresh_token': 'R2', 'expires_in': 900, 'token_type': 'bearer', 'user': null}), 200);
        }
        bodies.add(req.body);
        expect(req.headers['Content-Type'], contains('application/json'));
        if (first) {
          first = false;
          return http.Response('{}', 401);
        }
        return http.Response('{}', 200);
      }),
      baseUrl: 'https://api.test',
    );
    await s.setTokens(access: 'A', refresh: 'R1', expiresInSeconds: 900);
    await s.send('POST', '/v1/profiles', body: {'label': 'Me'});
    expect(bodies, ['{"label":"Me"}', '{"label":"Me"}']);
  });

  test('load() restores saved tokens; clear() forgets them', () async {
    final (s, _, store, _) = await make();
    final fresh = Session(store: store, client: MockClient((_) async => http.Response('{}', 200)), baseUrl: 'https://api.test');
    expect(fresh.hasTokens, isFalse);
    await fresh.load();
    expect(fresh.hasTokens, isTrue);
    await s.clear();
    expect(await store.read(), isNull);
  });

  test('stored session round-trips and rejects damaged data', () {
    final s = StoredSession(accessToken: 'a', refreshToken: 'r', accessExpiresAt: DateTime.utc(2026, 1, 1), userJson: {'id': 'x'});
    final back = StoredSession.fromJson(s.toJson())!;
    expect((back.accessToken, back.refreshToken, back.userJson!['id']), ('a', 'r', 'x'));
    expect(StoredSession.fromJson({'a': 1}), isNull);
    expect(StoredSession.fromJson({'a': 'a', 'r': 'r', 'e': 'not a date'}), isNull);
  });
}
