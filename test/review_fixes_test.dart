import 'dart:async';

import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/auth/token_store.dart';
import 'package:astrodaily/features/legal/legal_web_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Problems an independent review found, each kept as a test.
Finder k(String key) => find.byKey(ValueKey(key));

const consentedNew = AppUser(id: 'u1', email: 'asha@example.com', name: 'Asha Verma', consentVersion: '2026-11');

Future<Harness> openSetup(WidgetTester tester, {Map<String, Object> prefs = const {}}) {
  final api = FakeApi()..account = consentedNew;
  return pumpAuthApp(tester, prefs: prefs, api: api, store: MemoryTokenStore()..value = savedSession(consentedNew));
}

void main() {
  group('the web view only goes to our own pages', () {
    const origin = 'https://astro.example.com';
    test('our own pages are allowed', () {
      expect(allowNavigation('https://astro.example.com/legal/terms', origin), isTrue);
      expect(allowNavigation('https://astro.example.com/legal/privacy#data', origin), isTrue);
      expect(allowNavigation('about:blank', origin), isTrue);
    });
    test('other sites and other schemes are refused, and none of them throws', () {
      for (final url in ['https://evil.example.com/x', 'http://astro.example.com/legal/terms', 'https://astro.example.com:8443/x', 'mailto:help@example.com', 'tel:+911234567890', 'intent://x#Intent;scheme=http;end', 'javascript:alert(1)', 'file:///etc/passwd', '', 'not a url', ':::']) {
        expect(allowNavigation(url, origin), isFalse, reason: url);
      }
    });
  });

  group('place search', () {
    testWidgets('a slow answer for old text never replaces the newer results', (tester) async {
      final h = await openSetup(tester);
      final slow = Completer<List<Place>>();
      h.api.held['pun'] = slow;
      await tester.enterText(k('setup-place'), 'pun');
      await tester.pump(const Duration(milliseconds: 400)); // the search for "pun" starts and waits
      await tester.enterText(k('setup-place'), 'pune');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(k('place-${pune.id}'), findsOneWidget);
      slow.complete([punaura]); // the old answer arrives late
      await tester.pumpAndSettle();
      expect(k('place-${punaura.id}'), findsNothing);
      expect(k('place-${pune.id}'), findsOneWidget);
    });
  });

  group('small screens and big text', () {
    testWidgets('on a 320 wide phone the date and time sit one under the other and nothing overflows', (tester) async {
      await openSetup(tester);
      tester.view.physicalSize = const Size(960, 1920); // 320 x 640 dp
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getTopLeft(k('setup-time')).dy, greaterThan(tester.getTopLeft(k('setup-dob')).dy + 40));
      expect(tester.getTopLeft(k('setup-time')).dx, tester.getTopLeft(k('setup-dob')).dx);
    });

    testWidgets('on a 360 wide phone they stay side by side', (tester) async {
      await openSetup(tester);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(k('setup-time')).dy, tester.getTopLeft(k('setup-dob')).dy);
    });

    for (final lang in ['en', 'hi']) {
      testWidgets('with text 1.6 times bigger the setup page and the two-sign page do not overflow ($lang)', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final user = AppUser(id: 'u1', email: 'a@b.c', name: 'Asha Verma', language: lang, consentVersion: '2026-11');
        final api = FakeApi()
          ..account = user
          ..checkResult = const MoonSignCheck(candidates: [1, 2], needsChoice: true, nameHint: NameHint(syllable: 'a', sign: 1));
        await pumpAuthApp(tester, prefs: {'lang': lang}, api: api, store: MemoryTokenStore()..value = savedSession(user));
        expect(tester.takeException(), isNull);
        await completeBirthDetails(tester, unknownTime: true);
        expect(tester.takeException(), isNull);
        await tapKey(tester, const ValueKey('setup-continue'));
        expect(k('moon-choice-title'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('the two-sign page', () {
    testWidgets('a quick double tap on Confirm saves once and does not close anything else', (tester) async {
      final h = await openSetup(tester);
      h.api.checkResult = const MoonSignCheck(candidates: [1, 2], needsChoice: true, nameHint: NameHint(syllable: 'a', sign: 1));
      await completeBirthDetails(tester, unknownTime: true);
      await tester.tap(k('setup-continue'));
      await tester.pumpAndSettle();
      await tester.tap(k('moon-choice-confirm'));
      await tester.tap(k('moon-choice-confirm'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(h.api.log.where((l) => l == 'setup'), hasLength(1));
      expect(k('tab-0'), findsOneWidget);
    });
  });

  testWidgets('the Chart tab copes with a profile that has no birth time', (tester) async {
    final api = FakeApi()
      ..profiles.add(const BirthProfile(id: 'p1', label: 'Me', birthDate: '1990-05-15', placeName: 'Pune, Maharashtra', moonSign: 4));
    await pumpApp(tester, api: api);
    await tapKey(tester, const ValueKey('tab-1'));
    expect(find.text('15 May 1990 · Pune'), findsOneWidget);
    expect(find.textContaining('null'), findsNothing);
    expect(find.text('The full chart needs your birth time'), findsOneWidget);
  });
}
