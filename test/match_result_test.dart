import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:astrodaily/core/api/match.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/i18n/strings.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:astrodaily/core/theme/tokens.dart';
import 'package:astrodaily/features/chart/match_page.dart';
import 'package:astrodaily/features/chart/match_result_score.dart';
import 'package:astrodaily/features/chart/match_share_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

const _me = BirthProfile(
  id: 'p1',
  label: 'Me',
  birthDate: '1990-01-02',
  birthTime: '09:30',
  placeName: 'Pune',
);
const _other = BirthProfile(
  id: 'p2',
  label: 'Riya Sharma',
  birthDate: '1994-11-12',
  birthTime: '12:30',
  placeName: 'Bengaluru',
);

Finder _key(String key) => find.byKey(ValueKey(key));

MatchResult _match({bool? allFull}) {
  final json =
      jsonDecode(File('test/fixtures/match.json').readAsStringSync())
          as Map<String, dynamic>;
  (json['a'] as Map<String, dynamic>)['label'] = 'Me';
  (json['b'] as Map<String, dynamic>)['label'] = _other.label;
  if (allFull != null) {
    json['total'] = allFull ? 36 : 0;
    for (final part in (json['parts'] as List).cast<Map<String, dynamic>>()) {
      part['points'] = allFull ? part['max'] : 0;
    }
  }
  return MatchResult.fromJson(json);
}

class _MatchApi extends FakeApi {
  _MatchApi(this.result) {
    profiles.addAll([_me, _other]);
  }
  final MatchResult result;

  @override
  Future<MatchResult> matchWith(String profileId, {bool swap = false}) async =>
      result;
}

Future<_MatchApi> _openResult(
  WidgetTester tester, {
  bool? allFull,
  String lang = 'en',
}) async {
  final api = _MatchApi(_match(allFull: allFull));
  await pumpApp(tester, api: api, prefs: {'lang': lang});
  final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
  unawaited(
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => const MatchResultPage(profile: _other),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return api;
}

void main() {
  testWidgets(
    'ranks highlights, renders the checks in pairs and previews the summary',
    (tester) async {
      const fullSummary =
          'You fit easily in many ways. More text about how you both '
          'show up in the relationship and work through everyday disagreements. '
          'The areas worth discussing are a chance to talk about the way that each '
          'of you likes to feel supported when there is a change of plans. '
          'Check back in after taking some time to reflect.';
      final api = await _openResult(tester);
      api.summaryText = fullSummary;
      final swap = _key('match-swap');
      await tester.tap(swap);
      await tester.pumpAndSettle();

      final strongest = _key('match-strongest');
      expect(
        find.descendant(
          of: strongest,
          matching: find.text('Health, energy · Emotional bond'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _key('match-talk-about'),
          matching: find.text('Friendship'),
        ),
        findsOneWidget,
      );
      final nadi = _key('match-part-nadi');
      final bhakoot = _key('match-part-bhakoot');
      expect(tester.getTopLeft(nadi).dy, tester.getTopLeft(bhakoot).dy);
      expect(
        tester.getTopLeft(nadi).dx,
        lessThan(tester.getTopLeft(bhakoot).dx),
      );
      LinearProgressIndicator bar(String key) => tester.widget(
        find.descendant(
          of: _key('match-part-$key'),
          matching: find.byType(LinearProgressIndicator),
        ),
      );
      expect((bar('nadi').value, bar('nadi').color), (1, Night.teal));
      expect((bar('yoni').value, bar('yoni').color), (.75, Night.gold));
      expect(tester.widget<Text>(_key('summary-text')).maxLines, 3);
      await tapKey(tester, const ValueKey('summary-read-more'));
      expect(tester.widget<Text>(_key('summary-full-text')).data, fullSummary);
    },
  );

  testWidgets('the all-full match only shows Strongest', (tester) async {
    await _openResult(tester, allFull: true);
    expect(_key('match-strongest'), findsOneWidget);
    expect(_key('match-talk-about'), findsNothing);
  });

  testWidgets(
    'zero match has no Strongest, and Nadi and Bhakoot sheets explain exceptions',
    (tester) async {
      await _openResult(tester, allFull: false, lang: 'hi');
      expect(_key('match-strongest'), findsNothing);
      expect(_key('match-talk-about'), findsOneWidget);
      for (final check in ['nadi', 'bhakoot']) {
        final tile = _key('match-part-$check');
        final bar = tester.widget<LinearProgressIndicator>(
          find.descendant(
            of: tile,
            matching: find.byType(LinearProgressIndicator),
          ),
        );
        expect((bar.value, bar.color), (0, Night.rose));
        await tapKey(tester, ValueKey('match-part-$check'));
        expect(_key('match-detail-$check'), findsOneWidget);
        expect(find.textContaining('अपवाद'), findsOneWidget);
        expect(find.textContaining('ज्योतिषी'), findsOneWidget);
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await tester.pumpAndSettle();
      }
    },
  );

  for (final fromSheet in [false, true]) {
    testWidgets(
      'opens Dhruv without sending from ${fromSheet ? 'a detail sheet' : 'the result'}',
      (tester) async {
        final api = await _openResult(tester);
        if (fromSheet) {
          await tapKey(tester, const ValueKey('match-part-yoni'));
          expect(_key('match-detail-yoni'), findsOneWidget);
          expect(find.text('3 of 4'), findsOneWidget);
          expect(find.text('Sheep'), findsOneWidget);
          expect(find.text('Buffalo'), findsOneWidget);
          expect(find.text('ONE THING TO TRY'), findsOneWidget);
          expect(api.summaryCalls, 1);
          await tester.ensureVisible(find.text('Ask Dhruv about this'));
          await tester.tap(find.text('Ask Dhruv about this'));
          await tester.pumpAndSettle();
        } else {
          await tapKey(tester, const ValueKey('match-ask'));
        }
        expect(_key('ask-topic-chip'), findsOneWidget);
        expect(api.chatRequests, isEmpty);
        await tester.enterText(
          _key('ask-input'),
          'What should we talk through?',
        );
        await tester.tap(_key('ask-send'));
        await tester.pumpAndSettle();
        final topic = api.chatRequests.single.topic;
        expect(topic?.source, 'match');
        expect(topic?.label, 'Compatibility');
        expect(topic?.note, contains('Total: 28.5/36. Band: A good match.'));
        expect(
          topic?.note,
          fromSheet
              ? startsWith('Focus: yoni 3/4.')
              : isNot(contains('Focus:')),
        );
        expect(topic?.note, isNot(contains('Riya')));
      },
    );
  }

  testWidgets(
    'a narrow viewport at 200% text scale scrolls through the result and sheet',
    (tester) async {
      tester.view.physicalSize = const Size(320, 560);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      SharedPreferences.setMockInitialValues({'lang': 'hi'});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(_MatchApi(_match())),
            sharedPreferencesProvider.overrideWithValue(prefs),
          ],
          child: const MaterialApp(home: MatchResultPage(profile: _other)),
        ),
      );
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('match-part-graha_maitri'));
      await tester.ensureVisible(find.text('इस बारे में ध्रुव से पूछें'));
      await tester.pumpAndSettle();
      expect(
        find.text('इस बारे में ध्रुव से पूछें').hitTestable(),
        findsOneWidget,
      );
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      await tester.ensureVisible(_key('match-share'));
      await tester.pumpAndSettle();
      expect(_key('match-share').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'only the two first names, score, band and app name are rendered to the PNG',
    () async {
      final share = MatchShareCard.fromMatch(
        _match(),
        'en',
        yourFirstName: '  Asha  ',
      );
      expect(share.lines, [
        'AstroDaily',
        'Asha ♥ Riya',
        '28.5 / 36',
        'A good match',
      ]);
      expect(MatchShareCard.fromMatch(_match(), 'hi').lines.last, 'अच्छा मेल');
      final codec = await ui.instantiateImageCodec(await share.toPng());
      final frame = await codec.getNextFrame();
      expect((frame.image.width, frame.image.height), (960, 640));
      frame.image.dispose();
      codec.dispose();
    },
  );

  test(
    'the topic note contains all scores, stays under 600 characters and excludes personal details',
    () {
      final match = _match();
      final topic = matchAskTopic(
        match,
        const Strings('hi'),
        part: match.parts.last,
      );
      expect(topic.label, 'कुंडली मिलान');
      expect(topic.note, startsWith('Focus: nadi 8/8.'));
      expect(topic.note.runes.length, lessThanOrEqualTo(600));
      for (final part in match.parts) {
        expect(topic.note, contains('${part.key} ${matchPartScore(part)}'));
      }
      for (final private in [
        'Asha',
        'Riya',
        'Sharma',
        'Bengaluru',
        'Cancer',
        'Libra',
        'Swati',
        'Pushya',
        'Antya',
        _other.birthDate,
        _other.birthTime,
      ]) {
        expect(topic.note, isNot(contains(private)));
      }
    },
  );

  testWidgets('text weights keep w800 only on total score in result and part score in detail sheet', (tester) async {
    List<String> textsAtWeight(FontWeight w) => [
      for (final t in tester.widgetList<Text>(find.byType(Text)))
        if (t.style?.fontWeight == w) t.data ?? t.textSpan?.toPlainText() ?? '',
    ];

    await _openResult(tester);
    expect(textsAtWeight(FontWeight.w800), ['28.5']);
    expect(textsAtWeight(FontWeight.w700), isEmpty);

    await tester.ensureVisible(_key('match-part-nadi'));
    await tester.tap(_key('match-part-nadi'));
    await tester.pumpAndSettle();
    final sheetTextsAtWeight = [
      for (final t in tester.widgetList<Text>(
        find.descendant(of: _key('match-detail-nadi'), matching: find.byType(Text)),
      ))
        if (t.style?.fontWeight == FontWeight.w800) t.data ?? t.textSpan?.toPlainText() ?? '',
    ];
    expect(sheetTextsAtWeight, ['8 of 8']);
    expect(textsAtWeight(FontWeight.w700), isEmpty);
  });
}
