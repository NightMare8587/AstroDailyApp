import 'dart:async';
import 'dart:convert';

import 'package:astrodaily/core/api/api_client.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/auth/session.dart';
import 'package:astrodaily/core/auth/token_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers.dart';

/// The app's fake server, except that signing in goes through the real client and its retries.
class _SignInApi extends FakeApi {
  _SignInApi(List<Object> answers) {
    final client = MockClient((req) async {
      tokens.add((jsonDecode(req.body) as Map<String, dynamic>)['id_token'] as String);
      final answer = answers[tokens.length - 1];
      if (answer is! int) throw answer;
      if (answer != 200) return http.Response('no', answer);
      return http.Response(
          jsonEncode({'access_token': 'a', 'refresh_token': 'r', 'expires_in': 600, 'user': loginResult.toJson()}), 200);
    });
    _real = ApiClient(
      client: client,
      baseUrl: 'https://api.test',
      session: Session(store: MemoryTokenStore(), client: client, baseUrl: 'https://api.test'),
      wait: (d) async => waits.add(d.inSeconds),
    );
  }

  late final ApiClient _real;
  final tokens = <String>[];
  final waits = <int>[];

  @override
  Future<AppUser> loginWithGoogle(String idToken) async => account = await _real.loginWithGoogle(idToken);
}

void main() {
  const signIn = ValueKey('sign-in');

  Future<(_SignInApi, Harness)> tapSignIn(WidgetTester tester, List<Object> answers) async {
    final api = _SignInApi(answers);
    final h = await pumpAuthApp(tester, prefs: {'rashi': 4}, api: api);
    await tapKey(tester, signIn);
    return (api, h);
  }

  testWidgets('a 502 then 200 signs in with one account picker', (tester) async {
    final (api, h) = await tapSignIn(tester, [502, 200]);
    expect(api.tokens, ['google-token-1', 'google-token-1']);
    expect(api.waits, [2]);
    expect(h.google.signIns, 1);
    expect(find.byKey(signIn), findsNothing);
  });

  testWidgets('three 502s show the usual error', (tester) async {
    final (api, h) = await tapSignIn(tester, [502, 502, 502]);
    expect(api.tokens.length, 3);
    expect(api.waits, [2, 4]);
    expect(h.google.signIns, 1);
    expect(find.text('Could not sign in. Please try again.'), findsOneWidget);
  });

  testWidgets('503 and a failed connection are retried too', (tester) async {
    final (api, _) = await tapSignIn(tester, [503, http.ClientException('refused'), 200]);
    expect(api.tokens.length, 3);
    expect(find.byKey(signIn), findsNothing);
  });

  testWidgets('a 504 is retried', (tester) async {
    final (api, _) = await tapSignIn(tester, [504, 200]);
    expect(api.tokens.length, 2);
  });

  testWidgets('401, 500 and a timeout are not retried', (tester) async {
    for (final answer in <Object>[401, 500, TimeoutException('slow')]) {
      final (api, _) = await tapSignIn(tester, [answer]);
      expect(api.tokens.length, 1);
      expect(api.waits, isEmpty);
      expect(find.byKey(signIn), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
