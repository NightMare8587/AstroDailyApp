import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:astrodaily/core/api/api_client.dart';
import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/api/chat.dart';
import 'package:astrodaily/core/api/followups.dart';
import 'package:astrodaily/core/auth/session.dart';
import 'package:astrodaily/core/auth/token_store.dart';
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
    expect(r.places.single.nameHi, 'पुणे');
    expect(r.similar, isFalse); // an older server does not say
    expect(seen.single.path, '/v1/places/search');
    expect(seen.single.queryParameters, {'q': 'पुणे', 'limit': '5'});
  });

  test('searchPlaces says when the results are only suggestions', () async {
    final api = clientFor((_) => http.Response('{"results": [{"id": 1, "name": "Pune"}], "similar": true}', 200));
    expect((await api.searchPlaces('Punne')).similar, isTrue);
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

  group('signed-in calls', () {
    const userJson = {
      'id': 'u1', 'email': 'asha@example.com', 'name': 'Asha', 'language': 'en', 'consent_version': null, 'home_place': null,
    };
    Future<(ApiClient, List<http.Request>, MemoryTokenStore)> signedIn(http.Response Function(http.Request) handler) async {
      final reqs = <http.Request>[];
      final store = MemoryTokenStore();
      final client = MockClient((req) async {
        reqs.add(req);
        return handler(req);
      });
      final session = Session(store: store, client: client, baseUrl: 'https://api.test');
      await session.setTokens(access: 'A1', refresh: 'R1', expiresInSeconds: 900);
      return (ApiClient(baseUrl: 'https://api.test', client: client, session: session), reqs, store);
    }

    test('Muhurta preview sends only task, place and direction and decodes the public fields', () async {
      final (api, reqs, _) = await signedIn((_) => http.Response(
        '{"first":null,"second":{"date":"2026-12-29","rating":"good"},'
        '"best_ahead":true,"more_count":2,"timezone":"Asia/Kolkata","tara_applied":true}',
        200,
      ));
      final preview = await api.muhurtaPreview('travel', placeId: 42, direction: 'south');
      expect(reqs.single.url.path, '/v1/me/muhurta/preview');
      expect(reqs.single.url.queryParameters, {'task': 'travel', 'place_id': '42', 'direction': 'south'});
      expect(preview.first, isNull);
      expect(preview.second, (date: DateTime(2026, 12, 29), rating: 'good'));
      expect((preview.bestAhead, preview.moreCount, preview.timezone, preview.taraApplied),
        (true, 2, 'Asia/Kolkata', true));
    });

    test('paywall views and the offers preference use the account endpoints', () async {
      var response = '{}';
      final (api, reqs, _) = await signedIn((req) => req.url.path == '/v1/me/paywall-seen'
          ? http.Response('', 204)
          : http.Response(response, 200));
      await api.paywallSeen();
      expect((reqs.last.method, reqs.last.url.path, reqs.last.body), ('POST', '/v1/me/paywall-seen', ''));
      expect(reqs.last.headers['authorization'], 'Bearer A1');
      expect(await api.offersOn(), isTrue);
      response = '{"offers_enabled":false}';
      expect(await api.offersOn(), isFalse);
      expect((reqs.last.method, reqs.last.url.path), ('GET', '/v1/me/notifications'));
      await api.setOffers(false);
      expect((reqs.last.method, reqs.last.url.path), ('PUT', '/v1/me/notifications'));
      expect(jsonDecode(reqs.last.body), {'offers_enabled': false});
    });

    test('loginWithGoogle posts the ID token and keeps the tokens it gets back', () async {
      final reqs = <http.Request>[];
      final store = MemoryTokenStore();
      final client = MockClient((req) async {
        reqs.add(req);
        return http.Response(jsonEncode({'access_token': 'ACC', 'refresh_token': 'REF', 'expires_in': 900, 'token_type': 'bearer', 'user': userJson}), 200);
      });
      final session = Session(store: store, client: client, baseUrl: 'https://api.test');
      final api = ApiClient(baseUrl: 'https://api.test', client: client, session: session);
      final user = await api.loginWithGoogle('the-google-token');
      expect(user.email, 'asha@example.com');
      expect(reqs.single.url.path, '/v1/auth/google');
      expect(jsonDecode(reqs.single.body), {'id_token': 'the-google-token'});
      expect(reqs.single.headers.containsKey('Authorization'), isFalse); // logging in is the one call without a bearer
      final saved = (await store.read())!;
      expect((saved.accessToken, saved.refreshToken), ('ACC', 'REF'));
      expect(saved.userJson!['email'], 'asha@example.com');
    });

    test('loginWithGoogle: a refused token or a dead network is an ApiException, and nothing is saved', () async {
      final store = MemoryTokenStore();
      final refused = MockClient((_) async => http.Response('{"detail":"Invalid Google token"}', 401));
      var api = ApiClient(baseUrl: 'https://api.test', client: refused, session: Session(store: store, client: refused, baseUrl: 'https://api.test'));
      await expectLater(api.loginWithGoogle('bad'), throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)));
      final down = MockClient((_) async => throw const SocketException('down'));
      api = ApiClient(baseUrl: 'https://api.test', client: down, session: Session(store: store, client: down, baseUrl: 'https://api.test'));
      await expectLater(api.loginWithGoogle('x'), throwsA(isA<ApiException>().having((e) => e.message, 'message', 'network')));
      expect(await store.read(), isNull);
    });

    test('registerDevice posts the token and accepts 201 Created; the alert switch reads and writes transit_enabled', () async {
      final (api, reqs, _) = await signedIn((req) {
        if (req.url.path == '/v1/me/devices') return http.Response(jsonEncode({'id': 'd1', 'platform': 'android', 'active': true}), 201);
        return http.Response(jsonEncode({'transit_enabled': req.method == 'PUT' ? jsonDecode(req.body)['transit_enabled'] : true}), 200);
      });
      await api.registerDevice('tok-aaaaaaaaaaaaaaaaaaaaaaaa');
      expect(reqs.last.method, 'POST');
      expect(jsonDecode(reqs.last.body), {'token': 'tok-aaaaaaaaaaaaaaaaaaaaaaaa', 'platform': 'android', 'dhruv': true, 'plan': 1});
      expect(await api.transitAlertsOn(), isTrue);
      await api.setTransitAlerts(false);
      expect(reqs.last.method, 'PUT');
      expect(reqs.last.url.path, '/v1/me/notifications');
      expect(jsonDecode(reqs.last.body), {'transit_enabled': false});
      await api.setExtraTips(false);
      expect(jsonDecode(reqs.last.body), {'extras_enabled': false});
    });

    test('sends the displayed recurring amount and supports servers that reject the field', () async {
      final (api, reqs, _) = await signedIn((request) {
        final body = jsonDecode(request.body) as Map;
        if (body.containsKey('shown_price')) return http.Response('Unknown field', 422);
        return http.Response('{"premium":true,"trial":true,"renewal_price":{"amount_micros":4990000,"currency":"USD"}}', 200);
      });
      const price = RenewalPrice(amountMicros: 4990000, currency: 'USD');
      final sub = await api.buy('monthly', 'play-token', shownPrice: price);
      expect(jsonDecode(reqs.first.body), {
        'product_id': 'monthly', 'purchase_token': 'play-token',
        'shown_price': {'amount_micros': 4990000, 'currency': 'USD'},
      });
      expect(jsonDecode(reqs.last.body), {'product_id': 'monthly', 'purchase_token': 'play-token'});
      expect(sub.renewalPrice?.amountMicros, 4990000);
      expect(sub.renewalPrice?.currency, 'USD');
      await api.buy(null, 'existing-token');
      expect(jsonDecode(reqs.last.body), {'purchase_token': 'existing-token'});
    });

    test('plans are asked for signed in; subscription and buy read the server answer; a refused purchase is an ApiException', () async {
      final sub = {'premium': true, 'plan': 'yearly', 'expires_at': '2027-11-29T10:00:00+00:00', 'auto_renewing': true, 'trial': true, 'provider': 'fake'};
      final (api, reqs, _) = await signedIn((req) {
        if (req.url.path == '/v1/plans') return http.Response(jsonEncode({'provider': 'fake', 'plans': [{'id': 'monthly', 'period_days': 30, 'price_inr': 49, 'trial_days': 7}]}), 200);
        if (req.method == 'POST') return http.Response(jsonEncode(req.body.contains('bad') ? {'detail': 'x'} : sub), req.body.contains('bad') ? 422 : 200);
        return http.Response(jsonEncode(sub), 200);
      });
      final plans = await api.plans();
      expect((plans.provider, plans.byId('monthly')!.priceInr, plans.byId('yearly')), ('fake', 49, null));
      expect(reqs.last.headers['Authorization'], 'Bearer A1'); // signed in: the server can tell a test user
      expect(reqs.last.url.queryParameters['gateways'], 'razorpay');
      final got = await api.subscription();
      expect((got.premium, got.plan, got.trial, got.autoRenewing), (true, 'yearly', true, true));
      expect(got.expiresAt, isNotNull);
      await api.buy('yearly', 'fake:yearly:trial:abc');
      expect(reqs.last.url.path, '/v1/me/subscription');
      expect(jsonDecode(reqs.last.body), {'product_id': 'yearly', 'purchase_token': 'fake:yearly:trial:abc'});
      await expectLater(api.buy('yearly', 'bad-token'), throwsA(isA<ApiException>().having((e) => e.status, 'status', 422)));
    });

    test('updateMe sends only what changed; clearing the home city sends an explicit null', () async {
      final (api, reqs, _) = await signedIn((_) => http.Response(jsonEncode(userJson), 200));
      await api.updateMe(consentVersion: '2026-11');
      expect(reqs.last.method, 'PATCH');
      expect(reqs.last.url.path, '/v1/me');
      expect(jsonDecode(reqs.last.body), {'consent_version': '2026-11'});
      await api.updateMe(language: 'hi', homePlaceId: 1259229);
      expect(jsonDecode(reqs.last.body), {'language': 'hi', 'home_place_id': 1259229});
      await api.updateMe(clearHomePlace: true);
      expect(jsonDecode(reqs.last.body), {'home_place_id': null});
      expect(reqs.last.headers['Authorization'], 'Bearer A1');
    });

    test('createProfile posts the birth details and expects 201', () async {
      final (api, reqs, _) = await signedIn((_) => http.Response(jsonEncode({
            'id': 'p1', 'label': 'Me', 'birth_date': '1990-05-15', 'birth_time': '10:00:00', 'place_id': 1, 'place_name': 'Pune', 'latitude': 1.0,
            'longitude': 2.0, 'timezone': 'Asia/Kolkata', 'utc_offset_minutes': null, 'created_at': 'x', 'updated_at': 'x',
          }), 201));
      final p = await api.createProfile(label: 'Me', birthDate: '1990-05-15', birthTime: '10:00', placeId: 1259229);
      expect(reqs.single.url.path, '/v1/profiles');
      expect(jsonDecode(reqs.single.body), {'label': 'Me', 'birth_date': '1990-05-15', 'birth_time': '10:00', 'place_id': 1259229});
      expect(p.birthTime, '10:00'); // seconds trimmed for display
    });

    test('a validation error from the server carries its message', () async {
      final (api, _, _) = await signedIn((_) => http.Response('{"detail":"birth_date must be between 1800 and 2200"}', 422));
      await expectLater(api.createProfile(label: 'Me', birthDate: '1700-01-01', birthTime: '10:00', placeId: 1),
          throwsA(isA<ApiException>().having((e) => e.status, 'status', 422).having((e) => e.message, 'message', contains('1800'))));
    });

    test('myCard asks for the personal card with language, date and place', () async {
      final (api, reqs, _) = await signedIn((_) => http.Response.bytes(utf8.encode(card), 200));
      await api.myCard(lang: 'hi', date: DateTime(2026, 3, 4), placeId: 1259229);
      expect(reqs.single.url.path, '/v1/me/horoscope');
      expect(reqs.single.url.queryParameters, {'lang': 'hi', 'date': '2026-03-04', 'place_id': '1259229'});
    });

    test('Dhruv welcome posts only the language and reads the marked conversation', () async {
      final (api, requests, _) = await signedIn((req) {
        switch (req.url.path) {
          case '/v1/chat/welcome':
            return http.Response(jsonEncode({
              'conversation_id': 'dhruv', 'message': 'Welcome', 'created': false, 'chips': ['a', 'b', 'c'],
            }), 200);
          case '/v1/chat/conversations':
            return http.Response('[{"id":"legacy"},{"id":"dhruv","kind":"dhruv"}]', 200);
          default:
            return http.Response('{"kind":"dhruv","messages":[{"role":"assistant","text":"Welcome"}]}', 200);
        }
      });
      final welcome = await api.dhruvWelcome(lang: 'hi');
      expect(requests.single.method, 'POST');
      expect(jsonDecode(requests.single.body), {'lang': 'hi'});
      expect(welcome.created, isFalse);
      expect(welcome.chips, ['a', 'b', 'c']);
      final history = await api.chatHistory();
      expect(requests.last.url.path, '/v1/chat/conversations/dhruv');
      expect(history.id, welcome.conversationId);
      expect(history.kind, 'dhruv');
      expect(history.messages.single.text, welcome.message);
    });

    test('sendChat reads the answer as it arrives: pieces, a swap, then done with the messages left', () async {
      const body = 'event: delta\ndata: {"text": "Hel"}\n\nevent: delta\ndata: {"text": "lo"}\n\n'
          'event: replace\ndata: {"text": "Hello there"}\n\nevent: done\ndata: {"reply": {}, "remaining_today": 27}\n\n';
      final (api, reqs, _) = await signedIn((_) => http.Response.bytes(utf8.encode(body), 200));
      final events = await api.sendChat('c1', 'Hi', lang: 'en').toList();
      expect(events.map((e) => e.runtimeType.toString()), ['ChatDelta', 'ChatDelta', 'ChatReplace', 'ChatDone']);
      expect((events[0] as ChatDelta).text + (events[1] as ChatDelta).text, 'Hello');
      expect((events[2] as ChatReplace).text, 'Hello there');
      expect((events[3] as ChatDone).remaining, 27);
      expect((reqs.single.method, reqs.single.url.path), ('POST', '/v1/chat/conversations/c1/messages/stream'));
      expect(jsonDecode(reqs.single.body), {'text': 'Hi', 'lang': 'en', 'dhruv': true});
    });

    test('a reply can carry an event to ask about; an odd one never costs the reply', () async {
      Future<DhruvFollowup?> offer(String followup) async {
        final (api, _, _) = await signedIn((_) => http.Response.bytes(utf8.encode('event: done\ndata: {"remaining_today": 2, "followup": $followup}\n\n'), 200));
        return (await api.sendChat('c1', 'Hi', lang: 'en').single as ChatDone).followup;
      }

      final f = await offer('{"id": "f1", "label": "job interview", "kind": "interview", "date": "2027-01-01"}');
      expect((f!.id, f.label, f.date, f.accepted), ('f1', 'job interview', '2027-01-01', false));
      for (final odd in ['null', '7', '{"id": "f1"}', '{"id": "f1", "label": "x", "date": "soon"}']) {
        expect(await offer(odd), isNull, reason: odd);
      }
    });

    test('messages carry chips, source and time, or none of them from an older server', () async {
      const body = '{"kind": "dhruv", "messages": [{"role": "assistant", "text": "Old"}, {"role": "assistant", "text": "New", "source": "reminder",'
          ' "created_at": "2026-12-31T06:10:00Z", "chips": ["Money", " ", 3, "Family"]}, {"role": "user", "text": "Me", "chips": null}]}';
      final (api, _, _) = await signedIn((_) => http.Response(body, 200));
      final m = (await api.chatConversation('c1')).messages;
      expect((m[0].source, m[0].createdAt), (null, null));
      expect(m[0].chips, isEmpty);
      expect((m[1].source, m[1].createdAt), ('reminder', DateTime.utc(2026, 12, 31, 6, 10)));
      expect(m[1].chips, ['Money', 'Family']);
      expect(m[2].chips, isEmpty);
    });

    test('follow-ups, seen and frequency ask for the right things', () async {
      final (api, reqs, _) = await signedIn((r) => switch ((r.method, r.url.path)) {
            ('GET', '/v1/me/dhruv/followups') => http.Response(
                '{"items": [{"id": "f1", "label": "exam", "kind": "exam", "date": "2027-01-01", "status": "accepted"}, {"id": 4}]}', 200),
            ('POST', '/v1/me/dhruv/followups/f1/accept') => http.Response('{"id": "f1"}', 200),
            ('DELETE', _) || ('POST', '/v1/me/dhruv/seen') => http.Response('', 204),
            _ => http.Response('{"dhruv_frequency": "important"}', 200),
          });
      expect((await api.followups()).single.accepted, isTrue);
      await api.acceptFollowup('f1');
      await api.deleteFollowup('f1');
      await api.dhruvSeen();
      expect(await api.dhruvFrequency(), DhruvFrequency.important);
      await api.setDhruvFrequency(DhruvFrequency.off);
      expect([for (final r in reqs) '${r.method} ${r.url.path}'].sublist(1, 4),
          ['POST /v1/me/dhruv/followups/f1/accept', 'DELETE /v1/me/dhruv/followups/f1', 'POST /v1/me/dhruv/seen']);
      expect(jsonDecode(reqs.last.body), {'dhruv_frequency': 'off'});

      final (old, _, _) = await signedIn((r) => r.method == 'GET' && r.url.path.endsWith('notifications') ? http.Response('{}', 200) : http.Response('{}', 404));
      expect(await old.dhruvFrequency(), isNull);
      await expectLater(old.followups(), throwsA(isA<ApiException>().having((e) => e.status, 'status', 404)));
      await expectLater(old.dhruvSeen(), throwsA(isA<ApiException>()));
    });

    test('sendChat attaches bounded screen context to the Dhruv message', () async {
      final (api, requests, _) = await signedIn((_) =>
          http.Response('event: done\ndata: {"remaining_today": 2}\n\n', 200));
      final events = await api.sendChat(
        'dhruv-thread',
        'Why?',
        lang: 'hi',
        topic: AskTopic(source: 'calendar', label: '🌙' * 81, note: 'क' * 601),
      ).toList();
      expect((requests.single.method, requests.single.url.path), (
        'POST', '/v1/chat/conversations/dhruv-thread/messages/stream',
      ));
      expect(jsonDecode(requests.single.body), {
        'text': 'Why?', 'lang': 'hi', 'dhruv': true,
        'topic': 'calendar', 'topic_label': '🌙' * 80, 'topic_note': 'क' * 600,
      });
      expect((events.single as ChatDone).remaining, 2);
    });

    test('sendChat sends one photo as base64 JSON and reads an optional action', () async {
      const body = 'event: done\ndata: {"remaining_today": 2, "action": {"type": "open_match"}}\n\n';
      final (api, reqs, _) = await signedIn((_) => http.Response(body, 200));
      final done = await api.sendChat(
        'c1', 'Hi', lang: 'en', photo: ChatPhoto(bytes: Uint8List.fromList([1, 2, 3])),
      ).single as ChatDone;
      expect(done.action, 'open_match');
      expect(jsonDecode(reqs.single.body), {
        'text': 'Hi', 'lang': 'en', 'dhruv': true,
        'image': {'mime_type': 'image/jpeg', 'data': 'AQID'},
      });
    });

    test('chat retry metadata distinguishes daily limits from rate limits', () async {
      var response = http.Response(
        '{"detail":"limit","reason":"daily_limit","premium":true,"retry_after_seconds":90}', 429,
      );
      final (api, _, _) = await signedIn((_) => response);
      await expectLater(api.sendChat('dhruv', 'Hi', lang: 'en'), emitsError(
        isA<ApiException>()
            .having((e) => e.reason, 'reason', 'daily_limit')
            .having((e) => e.premium, 'premium', true)
            .having((e) => e.retryAfterSeconds, 'retry seconds', 90),
      ));
      response = http.Response('{"detail":"slow down"}', 429);
      await expectLater(api.sendChat('dhruv', 'Hi', lang: 'en'), emitsError(
        isA<ApiException>().having((e) => e.reason, 'reason', isNull),
      ));
      response = http.Response(
        'event: done\ndata: {"remaining_today":0,"retry_after_seconds":60}\n\n', 200,
      );
      final last = await api.sendChat('dhruv', 'Hi', lang: 'en').single as ChatDone;
      expect((last.remaining, last.retryAfterSeconds), (0, 60));
    });

    test('sendChat: a status before the first word, a break-off and a missing end are all errors', () async {
      var (api, _, _) = await signedIn((_) => http.Response('{"detail":"limit"}', 429));
      await expectLater(api.sendChat('c1', 'Hi', lang: 'en').toList(), throwsA(isA<ApiException>().having((e) => e.status, 'status', 429)));
      (api, _, _) = await signedIn((_) => http.Response('event: delta\ndata: {"text": "Hel"}\n\nevent: error\ndata: {"status": 503}\n\n', 200));
      await expectLater(api.sendChat('c1', 'Hi', lang: 'en').toList(), throwsA(isA<ApiException>().having((e) => e.status, 'status', 503)));
      (api, _, _) = await signedIn((_) => http.Response('event: delta\ndata: {"text": "Hel"}\n\n', 200));
      await expectLater(api.sendChat('c1', 'Hi', lang: 'en').toList(), throwsA(isA<ApiException>())); // ended without "done"
    });

    test('listProfiles parses the list; deleteAccount wants 204', () async {
      var (api, reqs, _) = await signedIn((_) => http.Response(jsonEncode([{'id': 'p1', 'label': 'Me', 'birth_date': '1990-05-15', 'birth_time': '10:00:00', 'place_name': null}]), 200));
      expect((await api.listProfiles()).single.birthDate, '1990-05-15');
      (api, reqs, _) = await signedIn((_) => http.Response('', 204));
      await api.deleteAccount();
      expect((reqs.single.method, reqs.single.url.path), ('DELETE', '/v1/me'));
      (api, reqs, _) = await signedIn((_) => http.Response('', 500));
      await expectLater(api.deleteAccount(), throwsA(isA<ApiException>()));
    });

    test('logout tells the server which refresh token to revoke, and never throws', () async {
      var (api, reqs, _) = await signedIn((_) => http.Response('', 204));
      await api.logout();
      expect(reqs.single.url.path, '/v1/auth/logout');
      expect(jsonDecode(reqs.single.body), {'refresh_token': 'R1'});
      (api, reqs, _) = await signedIn((_) => throw const SocketException('down'));
      await api.logout(); // best effort
      (api, reqs, _) = await signedIn((_) => http.Response('', 204));
      await api.logout(pushToken: 'T1');
      expect(jsonDecode(reqs.single.body), {'refresh_token': 'R1', 'push_token': 'T1'});
    });

    test('reportDhruvReply posts reason, message_text, optional note and conversation_id, trimming long text', () async {
      var (api, reqs, _) = await signedIn((_) => http.Response('{"id":1,"status":"received"}', 201));
      await api.reportDhruvReply(reason: 'inaccurate', messageText: 'Wrong date', note: '  Off by 1 day  ', conversationId: 'c1');
      expect((reqs.single.method, reqs.single.url.path), ('POST', '/v1/chat/reports'));
      expect(jsonDecode(reqs.single.body), {
        'reason': 'inaccurate', 'message_text': 'Wrong date', 'note': 'Off by 1 day', 'conversation_id': 'c1',
      });
      await api.reportDhruvReply(reason: 'other', messageText: 'क' * 4050, note: 'न' * 550);
      final body = jsonDecode(reqs.last.body) as Map<String, dynamic>;
      expect((body['message_text'] as String).runes.length, 4000);
      expect((body['note'] as String).runes.length, 500);
      (api, reqs, _) = await signedIn((_) => http.Response('', 429));
      await expectLater(api.reportDhruvReply(reason: 'other', messageText: 'x'),
          throwsA(isA<ApiException>().having((e) => e.status, 'status', 429)));
    });

    test('fasts and setFasts hit /v1/me/fasts', () async {
      final (api, reqs, _) = await signedIn((req) => http.Response(
            jsonEncode({
              'kept': req.method == 'PUT' ? ['ekadashi', 'purnima'] : [],
              'timezone': 'Asia/Kolkata',
              'place': null,
              'fasts': [],
            }),
            200,
          ));
      final initial = await api.fasts();
      expect(initial.kept, isEmpty);
      expect((reqs.single.method, reqs.single.url.path), ('GET', '/v1/me/fasts'));

      final updated = await api.setFasts(['ekadashi', 'purnima']);
      expect(updated.kept, ['ekadashi', 'purnima']);
      expect((reqs.last.method, reqs.last.url.path), ('PUT', '/v1/me/fasts'));
      expect(jsonDecode(reqs.last.body), {'fasts': ['ekadashi', 'purnima']});
    });

    test('without a session every signed-in call says signed out', () async {
      final api = ApiClient(baseUrl: 'https://api.test', client: MockClient((_) async => http.Response('{}', 200)));
      await expectLater(api.me(), throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)));
      await expectLater(api.listProfiles(), throwsA(isA<ApiException>()));
    });
  });
}
