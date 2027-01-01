import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/state/auth.dart' show consentVersion;
import 'package:astrodaily/core/widget/widget_store.dart';
import 'package:astrodaily/core/widget/planet_widget_card.dart';
import 'package:astrodaily/core/widget/widget_background.dart';
import 'package:astrodaily/core/widget/widget_card.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'helpers.dart';

class MemoryConfigStore implements WidgetConfigStore {
  WidgetConfig? value;
  var cleared = 0;
  @override
  Future<WidgetConfig?> read() async => value;
  @override
  Future<void> write(WidgetConfig c) async => value = c;
  @override
  Future<void> clear() async {
    cleared++;
    value = null;
  }
}

http.Response json(Object body, [int status = 200]) => http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json'});

final card = {
  'date': '2026-11-29',
  'score': 4,
  'headline': 'A good day to finish pending work.',
  'paragraph': 'A steady day. Take one thing at a time.',
  'sign': {'en': 'Virgo', 'hi': 'कन्या'},
  'best_window': {'label': 'Amrit', 'start': '2026-11-29T14:46:00+05:30', 'end': '2026-11-29T16:05:00+05:30', 'reason': 'x'},
};

WidgetConfig config([String lang = 'en', DateTime? at]) => WidgetConfig(token: 'tok', lang: lang, issuedAt: at ?? DateTime.now().toUtc());

final planetsJson = jsonDecode(File('test/fixtures/planets.json').readAsStringSync()) as Map<String, dynamic>;

void main() {
  group('the planet widget refresh', () {
    Future<(List<List<PlanetWidgetCard>>, int)> run({required MemoryConfigStore store, required bool present, required http.Response Function() answer}) async {
      final drawn = <List<PlanetWidgetCard>>[];
      var cleared = 0;
      await refreshPlanetWidgetOnce(
        store: store,
        present: () async => present,
        fetch: (t, l) async => answer(),
        draw: (cards, iso) async => () async => drawn.add(cards),
        clear: () async => cleared++,
      );
      return (drawn, cleared);
    }

    test('draws the five cards when there is a widget and a token', () async {
      final (drawn, cleared) = await run(store: MemoryConfigStore()..value = config(), present: true, answer: () => json(planetsJson));
      expect(drawn.single, hasLength(5));
      expect(cleared, 0);
    });

    test('does nothing at all (not even a request) without a planet widget or without a token', () async {
      var asked = 0;
      for (final (store, present) in [(MemoryConfigStore()..value = config(), false), (MemoryConfigStore(), true)]) {
        await refreshPlanetWidgetOnce(
          store: store,
          present: () async => present,
          fetch: (t, l) async {
            asked++;
            return json(planetsJson);
          },
          draw: (c, i) async => fail('drew'),
          clear: () async => fail('cleared'),
        );
      }
      expect(asked, 0);
    });

    test('no birth time (409) blanks the widget; any other failure leaves what is there', () async {
      final store = MemoryConfigStore()..value = config();
      var (drawn, cleared) = await run(store: store, present: true, answer: () => json({'detail': 'x'}, 409));
      expect(drawn, isEmpty);
      expect(cleared, 1);
      for (final status in [500, 503, 401]) {
        (drawn, cleared) = await run(store: store, present: true, answer: () => json({'detail': 'x'}, status));
        expect(drawn, isEmpty, reason: '$status');
        expect(cleared, 0, reason: '$status');
      }
      (drawn, cleared) = await run(store: store, present: true, answer: () => http.Response('not json', 200));
      expect(drawn, isEmpty);
      expect(cleared, 0);
    });

    test('a lost connection leaves it alone', () async {
      await refreshPlanetWidgetOnce(
        store: MemoryConfigStore()..value = config(),
        present: () async => true,
        fetch: (t, l) async => throw Exception('offline'),
        draw: (c, i) async => fail('drew'),
        clear: () async => fail('cleared'),
      );
    });
  });

  group('reading the server card', () {
    test('paragraph, sign, score and the good time', () {
      final d = widgetCardDataFromServer(card, 'en', now: DateTime(2026, 11, 29, 6));
      expect(d.isoDate, '2026-11-29');
      expect(d.line, 'A steady day. Take one thing at a time.');
      expect(d.sign, 'Virgo');
      expect(d.score, 4);
      expect(d.goodRange, '14:46–16:05');
    });

    test('without a paragraph the headline is the line; without a window or sign there is none', () {
      final d = widgetCardDataFromServer({...card, 'paragraph': null, 'best_window': null, 'sign': null}, 'hi');
      expect(d.line, 'A good day to finish pending work.');
      expect(d.goodRange, isNull);
      expect(d.sign, '');
      expect(d.goodLabel, 'शुभ समय');
    });
  });

  group('the widget token', () {
    test('is asked for when there is none, or when it is a week old; not before', () {
      final now = DateTime.utc(2026, 11, 29);
      expect(needsNewWidgetToken(null, now), isTrue);
      expect(needsNewWidgetToken(config('en', now.subtract(const Duration(days: 6))), now), isFalse);
      expect(needsNewWidgetToken(config('en', now.subtract(const Duration(days: 8))), now), isTrue);
    });

    test('is saved with its language and read back', () {
      final c = WidgetConfig.fromJson(config('hi').toJson())!;
      expect((c.token, c.lang), ('tok', 'hi'));
      expect(WidgetConfig.fromJson({'t': 1}), isNull);
    });
  });

  group('one background refresh', () {
    late MemoryConfigStore store;
    late List<WidgetCardData> drawn;
    late int cleared;
    setUp(() {
      store = MemoryConfigStore()..value = config();
      drawn = [];
      cleared = 0;
    });

    Future<RefreshOutcome> run(Future<http.Response> Function(String, String) fetch) =>
        refreshWidgetOnce(store: store, fetch: fetch, draw: (d) async => () async => drawn.add(d), clearWidget: () async => cleared++);

    test('a good answer is drawn, using the widget token and the saved language', () async {
      String? token, lang;
      final out = await run((t, l) async {
        token = t;
        lang = l;
        return json(card);
      });
      expect(out, RefreshOutcome.drawn);
      expect((token, lang), ('tok', 'en'));
      expect(drawn.single.line, 'A steady day. Take one thing at a time.');
      expect(cleared, 0);
    });

    test('no widget token means nothing to do and nothing is fetched', () async {
      store.value = null;
      var called = false;
      expect(await run((t, l) async { called = true; return json(card); }), RefreshOutcome.signedOut);
      expect(called, isFalse);
      expect(drawn, isEmpty);
    });

    test('a refused token (signed out, revoked, expired) forgets the token and blanks the widget', () async {
      for (final status in [401, 402, 403, 404]) {
        store.value = config();
        cleared = 0;
        expect(await run((t, l) async => json({'detail': 'no'}, status)), RefreshOutcome.signedOut, reason: '$status');
        expect(store.value, isNull);
        expect(cleared, 1);
      }
      expect(drawn, isEmpty);
    });

    test('no connection or a server error keeps the token and the old picture, and asks to be retried', () async {
      expect(await run((t, l) async => throw Exception('offline')), RefreshOutcome.retry);
      expect(await run((t, l) async => json({}, 500)), RefreshOutcome.retry);
      expect(await run((t, l) async => json({'unexpected': true})), RefreshOutcome.retry); // not a card
      expect(store.value, isNotNull);
      expect(cleared, 0);
      expect(drawn, isEmpty);
    });
  });

  group('the app side', () {
    const me = BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', birthTime: '07:45', placeName: 'Pune, Maharashtra', moonSign: 4);

    testWidgets('opening the app starts the background refresh, with the person\'s language and a way to get the token', (tester) async {
      final api = FakeApi();
      api.profiles.add(me);
      final bridge = FakeWidgetBridge();
      await pumpApp(tester, api: api, prefs: {'lang': 'hi'}, overrides: [widgetBridgeProvider.overrideWithValue(bridge)]);
      expect(bridge.started, isNotEmpty);
      expect(bridge.started.last, 'hi');
      expect(await bridge.lastNewToken!(), startsWith('widget-token-'));
    });

    testWidgets('signing out stops the widget and blanks it', (tester) async {
      final api = FakeApi();
      api.profiles.add(me);
      final bridge = FakeWidgetBridge();
      await pumpApp(tester, api: api, overrides: [widgetBridgeProvider.overrideWithValue(bridge)]);
      expect(bridge.stopped, 0);
      await tester.tap(find.byKey(const ValueKey('tab-4')));
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('sign-out'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('signout-confirm')));
      await tester.pumpAndSettle();
      await tester.pumpAndSettle();
      expect(bridge.stopped, greaterThanOrEqualTo(1));
    });

    testWidgets('signing out blanks the widget before the server has answered, and the next person gets their own', (tester) async {
      final api = _SlowLogout()..profiles.add(me);
      final bridge = FakeWidgetBridge();
      await pumpApp(tester, api: api, overrides: [widgetBridgeProvider.overrideWithValue(bridge)]);
      expect(bridge.owners.last, 'u1');
      await tester.tap(find.byKey(const ValueKey('tab-4')));
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('sign-out'));
      expect(bridge.shown, isTrue);
      await tester.tap(find.byKey(const ValueKey('signout-confirm')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(api.answer.isCompleted, isFalse);
      expect(bridge.stopped, 1); // blanked while the sign-out call is still on its way
      expect(bridge.shown, isFalse);
      final updates = bridge.updates.length;
      api.answer.complete();
      await tester.pumpAndSettle();
      expect(bridge.stopped, greaterThanOrEqualTo(2));
      expect(bridge.updates.length, updates); // nothing of the old person is drawn afterwards

      api.loginResult = const AppUser(id: 'u2', email: 'ravi@example.com', onboarded: true, consentVersion: consentVersion);
      api.account = api.loginResult;
      api.profiles.add(me);
      await tapKey(tester, const ValueKey('sign-in'));
      expect(bridge.owners.last, 'u2');
    });

    testWidgets('deleting the account blanks the widget', (tester) async {
      final api = FakeApi()..profiles.add(me);
      final bridge = FakeWidgetBridge();
      await pumpApp(tester, api: api, overrides: [widgetBridgeProvider.overrideWithValue(bridge)]);
      await tester.tap(find.byKey(const ValueKey('tab-4')));
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('delete-account'));
      await tester.tap(find.byKey(const ValueKey('delete-confirm')));
      await tester.pumpAndSettle();
      expect(api.log, contains('delete'));
      expect(bridge.stopped, greaterThanOrEqualTo(1));
      expect(bridge.shown, isFalse);
    });
  });

  group('whose widget it is', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('a token kept from another person is thrown away, and one on its way at sign-out is not kept', () async {
      final store = MemoryConfigStore()..value = WidgetConfig(token: 'old', lang: 'en', issuedAt: DateTime.now().toUtc(), owner: 'u1');
      final background = WidgetBackground(store: store);
      try {
        await background.start(newToken: () async => 'new', lang: 'en', owner: 'u2');
      } catch (_) {} // there is no WorkManager in a test: the token is written before it is asked
      expect((store.value!.token, store.value!.owner), ('new', 'u2'));

      store.value = null;
      final token = Completer<String>();
      final starting = background.start(newToken: () => token.future, lang: 'en', owner: 'u2');
      await background.stop();
      token.complete('late');
      await starting;
      expect(store.value, isNull);
    });

    test('a refusal of an older token leaves the new person\'s token alone', () async {
      final store = MemoryConfigStore()..value = config();
      var cleared = 0;
      final out = await refreshWidgetOnce(
        store: store,
        fetch: (t, l) async {
          store.value = WidgetConfig(token: 'next', lang: 'en', issuedAt: DateTime.now().toUtc(), owner: 'u2');
          return json({}, 401);
        },
        draw: (d) async => () async {},
        clearWidget: () async => cleared++,
      );
      expect(out, RefreshOutcome.retry);
      expect(store.value!.token, 'next');
      expect(cleared, 0);
    });

    test('sign-out removes every widget\'s pictures, even when a widget cannot be told', () async {
      final dir = await Directory.systemTemp.createTemp('widget');
      addTearDown(() => dir.delete(recursive: true));
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const paths = MethodChannel('plugins.flutter.io/path_provider');
      const intents = MethodChannel('dev.fluttercommunity.plus/android_intent');
      messenger.setMockMethodCallHandler(paths, (call) async => dir.path);
      messenger.setMockMethodCallHandler(intents, (call) async => throw PlatformException(code: 'no'));
      addTearDown(() {
        messenger.setMockMethodCallHandler(paths, null);
        messenger.setMockMethodCallHandler(intents, null);
      });
      final kept = ['colour_widget.present', 'planet_widget.present'];
      for (final name in [
        'day_widget.png', 'day_widget.date', 'day_widget_1500.png', 'planet_widget.date', 'planet_widget_0.png',
        'planet_widget_4.png', 'colour_widget_2027-01-01_0000.png', 'colour_widget.for', ...kept,
      ]) {
        File('${dir.path}/$name').writeAsStringSync('x');
      }
      await WidgetStore.clear();
      expect([for (final f in dir.listSync()) f.uri.pathSegments.last]..sort(), kept);
    });
  });
}

class _SlowLogout extends FakeApi {
  final answer = Completer<void>();
  @override
  Future<void> logout({String? pushToken}) => answer.future;
}
