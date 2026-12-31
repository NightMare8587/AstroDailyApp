import 'dart:async';
import 'dart:io';

import 'package:astrodaily/core/api/api_client.dart';
import 'package:astrodaily/core/api/decision.dart';
import 'package:astrodaily/core/auth/session.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/auth/token_store.dart';
import 'package:astrodaily/features/auth/birth_details_page.dart';
import 'package:astrodaily/features/decision/decision_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers.dart';
import 'screens_test.dart' show loadFonts;

/// "What's on your mind?": the six choices, love's follow-up and "Something else".
/// SCREENSHOTS=1 flutter test test/mind_choices_test.dart --update-goldens writes pictures to /tmp.
void main() {
  Finder k(String key) => find.byKey(ValueKey(key));
  final shots = Platform.environment['SCREENSHOTS'] == '1';

  Future<FakeApi> open(WidgetTester tester, {String lang = 'en', bool small = false}) async {
    if (shots) await tester.runAsync(loadFonts);
    final user = AppUser.fromJson({...readyUser.toJson(), 'language': lang, 'hard_paywall': true, 'locked': true});
    final api = FakeApi()..account = user;
    await pumpAuthApp(tester, api: api, prefs: {'lang': lang}, store: MemoryTokenStore()..value = savedSession(user));
    if (small) {
      tester.view.physicalSize = const Size(960, 1700); // 320 dp wide
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
    }
    expect(find.byType(DecisionScreen), findsOneWidget);
    return api;
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (!shots) return;
    await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('/tmp/astrodaily-choices-shots/$name.png')));
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.ensureVisible(k(key));
    await tester.pumpAndSettle();
    await tester.tap(k(key));
    await tester.pumpAndSettle();
  }

  /// Lets the answer arrive, message by message.
  Future<void> arrive(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pumpAndSettle();
  }

  testWidgets('six choices, two in a row', (tester) async {
    await open(tester);
    await shot(tester, 'tiles_en');
    for (final id in ['love', 'job', 'money', 'family', 'studies', 'other']) {
      expect(k('choice-$id'), findsOneWidget);
    }
    expect(tester.getTopLeft(k('choice-love')).dy, tester.getTopLeft(k('choice-job')).dy);
    expect(tester.getTopLeft(k('choice-money')).dy, greaterThan(tester.getTopLeft(k('choice-love')).dy));
  });

  for (final id in ['job', 'money', 'family', 'studies']) {
    testWidgets('$id is asked straight away', (tester) async {
      final api = await open(tester);
      await tap(tester, 'choice-$id');
      await tester.tap(k('get-answer'));
      await arrive(tester);
      expect(api.asked.single, {'choice': id, 'partner': null, 'date': null, 'task': null});
      expect(analyticsLog.events, contains('decision_choice {choice: $id}'));
      expect(k('when-locked'), findsOneWidget);
    });
  }

  for (final id in ['single', 'trouble']) {
    testWidgets('$id asks for nobody else', (tester) async {
      final api = await open(tester);
      await tap(tester, 'choice-love');
      await tap(tester, 'love-$id');
      await tester.tap(k('get-answer'));
      await arrive(tester);
      expect(find.byType(BirthDetailsPage), findsNothing);
      expect(api.asked.single, {'choice': id, 'partner': null, 'date': null, 'task': null});
    });
  }

  testWidgets('only someone in mind asks for their birth details', (tester) async {
    final api = await open(tester);
    await tap(tester, 'choice-love');
    await shot(tester, 'love_en');
    await tap(tester, 'love-marriage');
    await tap(tester, 'get-answer');
    expect(find.byType(BirthDetailsPage), findsOneWidget);
    expect(api.asked, isEmpty);
  });

  testWidgets('something else: typed, confirmed, answered', (tester) async {
    final api = await open(tester);
    await tap(tester, 'choice-other');
    expect(k('choice-job'), findsNothing); // the tiles fold away
    await tester.tap(k('mind-ask'));
    await tester.pump();
    expect(api.understood, isEmpty); // nothing typed yet
    await tester.enterText(k('mind-text'), '  Will I get to go abroad for work this year?  ');
    await tester.pump();
    await shot(tester, 'other_en');
    await tap(tester, 'mind-ask');
    expect(api.understood.single, ('Will I get to go abroad for work this year?', 'en'));
    expect(find.text('You’re asking about working abroad. Did I get that right?'), findsOneWidget);
    await shot(tester, 'confirm_en');

    await tap(tester, 'mind-rewrite');
    expect(find.textContaining('go abroad for work'), findsOneWidget); // their words are still there
    await tap(tester, 'mind-ask');
    await tester.tap(k('mind-yes'));
    await arrive(tester);
    expect(api.asked.single, {'choice': 'other', 'partner': null, 'date': null, 'task': null, 'topic': 'travel'});
    expect(analyticsLog.events, contains('decision_choice {choice: other}'));
    expect(analyticsLog.events.join(), isNot(contains('abroad')));
  });

  testWidgets('an idea fills the box, and Back goes one step at a time', (tester) async {
    await open(tester);
    await tap(tester, 'choice-other');
    await tap(tester, 'mind-idea-1');
    expect(find.widgetWithText(TextField, 'Buying a home'), findsOneWidget);
    await tap(tester, 'mind-ask');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(k('mind-text'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(k('decision-title'), findsOneWidget);
    await tap(tester, 'choice-love');
    await tap(tester, 'mind-change');
    expect(k('decision-title'), findsOneWidget);
  });

  for (final (name, error) in [
    ('offline', ApiException('network')),
    ('a timeout', TimeoutException('slow')),
    ('422', ApiException('status', status: 422)),
    ('429', ApiException('status', status: 429)),
    ('500', ApiException('status', status: 500)),
  ]) {
    testWidgets('with $name there is no chart answer: the words stay and can be sent again', (tester) async {
      final api = await open(tester);
      api.understandError = error;
      await tap(tester, 'choice-other');
      await tester.enterText(k('mind-text'), 'Anything at all');
      await tester.pump();
      await tap(tester, 'mind-ask');
      expect(find.text('Could not reach Dhruv. Please try again.'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Anything at all'), findsOneWidget);
      expect(k('mind-yes'), findsNothing);
      expect(k('get-answer'), findsNothing);
      expect(k('mind-change'), findsOneWidget); // the tiles are one tap away
      expect(api.asked, isEmpty);
      expect(analyticsLog.events.where((e) => e.startsWith('decision_choice')), isEmpty);
      api.understandError = null;
      await tap(tester, 'mind-ask');
      expect(k('mind-unreached'), findsNothing);
      expect(k('mind-yes'), findsOneWidget);
    });
  }

  testWidgets('already answered elsewhere: the saved answer is loaded', (tester) async {
    final api = await open(tester);
    await tap(tester, 'choice-other');
    await tester.enterText(k('mind-text'), 'Anything');
    await tester.pump();
    api
      ..understandError = ApiException('status', status: 409)
      ..decisionAnswer = sampleAnswer('job');
    await tester.tap(k('mind-ask'));
    await arrive(tester);
    expect(find.text('First message.'), findsOneWidget);
    expect(api.asked, isEmpty);
  });

  test('a refusal never carries what was typed into the error', () async {
    const typed = 'zebra-marker';
    final session = Session(
      baseUrl: 'http://test',
      client: MockClient((r) async => http.Response('{"detail":[{"input":"$typed"}]}', 422)),
      store: MemoryTokenStore()..value = savedSession(readyUser),
    );
    await session.load();
    await expectLater(
      ApiClient(baseUrl: 'http://test', session: session).understandDecision(typed, 'en'),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 422).having((e) => '$e', 'text', isNot(contains(typed)))),
    );
  });

  test('half an answer from the server is no answer', () {
    expect(() => TopicGuess.fromJson({'kind': 'topic', 'line': 'x'}), throwsFormatException);
    expect(() => TopicGuess.fromJson({'kind': 'new', 'topic': 'job', 'line': 'x'}), throwsFormatException);
    expect(TopicGuess.fromJson({'kind': 'crisis', 'topic': null, 'line': 'x'}).topic, isNull);
  });

  for (final (name, letter, kept) in [('three', 'क्ष', 200), ('six', 'स्त्री', 100)]) {
    testWidgets('200 Hindi conjuncts of $name code points: never more than the server takes', (tester) async {
      final api = await open(tester, lang: 'hi');
      await tap(tester, 'choice-other');
      await tester.enterText(k('mind-text'), letter * 200);
      await tester.pump();
      await tap(tester, 'mind-ask');
      final sent = api.understood.single.$1;
      expect(sent.runes.length, lessThanOrEqualTo(600));
      expect(sent, startsWith(letter * (kept - 1)));
      if (name == 'three') expect(sent, letter * 200);
      expect(sent, (letter * 200).substring(0, sent.length));
    });
  }

  testWidgets('a choice is counted when it is made, before the page it opens, once each time', (tester) async {
    await open(tester);
    List<String> choices() => analyticsLog.events.where((e) => e.startsWith('decision_choice')).toList();
    await tap(tester, 'choice-love');
    await tap(tester, 'love-marriage');
    await tap(tester, 'get-answer');
    expect(find.byType(BirthDetailsPage), findsOneWidget);
    expect(choices(), ['decision_choice {choice: marriage}']);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tap(tester, 'mind-change');
    await tap(tester, 'choice-date');
    expect(choices(), ['decision_choice {choice: marriage}', 'decision_choice {choice: date}']);
  });

  testWidgets('the words shown when Dhruv cannot be reached, in both languages', (tester) async {
    for (final lang in ['en', 'hi']) {
      await tester.pumpWidget(const SizedBox()); // a fresh start for the second language
      final api = await open(tester, lang: lang);
      api.understandError = ApiException('network');
      await tap(tester, 'choice-other');
      await tester.enterText(k('mind-text'), lang == 'hi' ? 'क्या मेरा विदेश जाने का योग है?' : 'Will I get to go abroad?');
      await tester.pump();
      await tap(tester, 'mind-ask');
      expect(k('mind-unreached'), findsOneWidget);
      await shot(tester, 'unreached_$lang');
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('a crisis reply offers no chart answer', (tester) async {
    final api = await open(tester);
    api.guess = const TopicGuess(kind: 'crisis', line: 'Please talk to someone right now: 14416.');
    await tap(tester, 'choice-other');
    await tester.enterText(k('mind-text'), 'unsafe words');
    await tester.pump();
    await tap(tester, 'mind-ask');
    expect(find.textContaining('14416'), findsOneWidget);
    expect(k('mind-yes'), findsNothing);
    expect(k('get-answer'), findsNothing);
    await tap(tester, 'mind-rewrite');
    expect(k('mind-text'), findsOneWidget);
    expect(api.asked, isEmpty);
  });

  for (final lang in ['en', 'hi']) {
    for (final small in [false, true]) {
      testWidgets('every step fits: $lang${small ? ', 320 wide with 200% text' : ''}', (tester) async {
        final api = await open(tester, lang: lang, small: small);
        final name = '$lang${small ? '_small' : ''}';
        await shot(tester, 'tiles_$name');
        expect(tester.takeException(), isNull);
        await tap(tester, 'choice-love');
        await shot(tester, 'love_$name');
        expect(tester.takeException(), isNull);
        await tap(tester, 'mind-change');
        await tap(tester, 'choice-other');
        await tester.enterText(k('mind-text'), lang == 'hi' ? 'क्या इस साल मुझे विदेश में काम मिलेगा?' : 'Will I get to go abroad for work this year?');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await shot(tester, 'other_$name');
        expect(tester.takeException(), isNull);
        if (lang == 'hi') {
          api.guess = const TopicGuess(kind: 'topic', topic: 'travel', line: 'आप विदेश में काम के बारे में पूछ रहे हैं। क्या मैंने सही समझा?');
        }
        await tap(tester, 'mind-ask');
        await shot(tester, 'confirm_$name');
        expect(tester.takeException(), isNull);
        expect(api.understood.single.$2, lang);
      });
    }
  }
}
