import 'dart:convert';

import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/widget/widget_background.dart';
import 'package:astrodaily/core/widget/widget_card.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:flutter/material.dart';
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

void main() {
  group('reading the server card', () {
    test('paragraph, sign, score and the good time', () {
      final d = widgetCardDataFromServer(card, 'en');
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
        refreshWidgetOnce(store: store, fetch: fetch, draw: (d) async => drawn.add(d), clearWidget: () async => cleared++);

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
      for (final status in [401, 403, 404]) {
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
      await tester.tap(find.byKey(const ValueKey('tab-3')));
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('sign-out'));
      await tester.pumpAndSettle();
      expect(bridge.stopped, 1);
    });
  });
}
