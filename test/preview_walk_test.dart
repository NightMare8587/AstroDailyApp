import 'dart:io';
import 'dart:ui' as ui;

import 'package:astrodaily/core/sound/sounds.dart';
import 'package:astrodaily/preview/app.dart';
import 'package:astrodaily/preview/flags.dart';
import 'package:astrodaily/preview/words.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';
import 'screens_test.dart' show loadFonts;

/// The two walks through the build 26 dummy app (nothing here ships). With SHOTS=/absolute/folder they also save the
/// pictures: SHOTS=... flutter test test/preview_walk_test.dart
final _out = Platform.environment['SHOTS'] ?? '';

Finder _k(String key) => find.byKey(ValueKey(key));

/// Some screens animate for ever (a typing dot, a spinner), so time is pumped in steps.
Future<void> _wait(WidgetTester tester, [int steps = 12]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _tap(WidgetTester tester, String key) async {
  expect(_k(key), findsOneWidget, reason: 'nothing to tap: $key');
  await tester.ensureVisible(_k(key));
  await tester.pump();
  await tester.tap(_k(key));
  expect(tester.takeException(), isNull, reason: 'after $key');
  await _wait(tester);
}

Future<void> _back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await _wait(tester);
}

Future<void> _save(WidgetTester tester, String? name) async {
  expect(tester.takeException(), isNull, reason: name);
  expect(find.textContaining('couldn’t'), findsNothing, reason: name);
  if (_out.isEmpty || name == null) return;
  previewStrip.value = false;
  await _wait(tester, 2);
  for (final e in find.byType(Image).evaluate().toList()) {
    await tester.runAsync(() => precacheImage((e.widget as Image).image, e));
  }
  await _wait(tester, 2);
  await tester.runAsync(() async {
    final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
    final image = await layer.toImage(Offset.zero & tester.view.physicalSize);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_out/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
  previewStrip.value = true;
  await _wait(tester, 2);
}

Future<void> _start(WidgetTester tester, {required bool ad, required String lang, Size size = const Size(393, 852)}) async {
  await tester.runAsync(loadFonts);
  await initializeDateFormatting();
  debugDisableShadows = false;
  trialStart = DateTime(2027, 1, 1);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = size * 2;
  tester.view.padding = const FakeViewPadding(top: 52, bottom: 24);
  tester.view.viewPadding = const FakeViewPadding(top: 52, bottom: 24);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(PreviewApp(prefs: prefs, extra: [soundPlayerProvider.overrideWithValue(FakeSoundPlayer())]));
  await _wait(tester);
  await _tap(tester, 'choose-${ad ? 'ad' : 'organic'}-$lang');
}

Future<void> _end(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 30));
  debugDisableShadows = true;
  previewBuild26 = false;
  previewPaywall = null;
}

/// Question, first answer, one reply, and the paywall that opens by itself.
Future<void> _firstVisit(WidgetTester tester, String lang, {String? answerShot, String? replyShot}) async {
  await _tap(tester, 'choice-job');
  await _tap(tester, 'get-answer');
  await _wait(tester, 30); // the messages arrive one at a time
  await _save(tester, answerShot);
  await _tap(tester, 'follow-up-0');
  expect(find.textContaining(lang == 'en' ? '2 messages left' : '2 संदेश'), findsOneWidget);
  await _save(tester, replyShot);
  await _wait(tester, 36); // time to read, then the paywall
  expect(_k('buy'), findsOneWidget);
}

Future<void> _pay(WidgetTester tester) async {
  await _tap(tester, 'buy');
  expect(_k('fake-pay'), findsOneWidget);
  await _tap(tester, 'fake-pay');
}

void main() {
  for (final lang in ['en', 'hi']) {
    testWidgets('organic walk $lang', (tester) async {
      final en = lang == 'en';
      await _start(tester, ad: false, lang: lang);
      await _firstVisit(tester, lang, answerShot: en ? '01-first-answer-en' : null, replyShot: '02-dhruv-live-reply-$lang');
      expect(find.textContaining(W(lang).optionalLine), findsOneWidget); // the open version says so
      await _save(tester, '03-paywall-first-$lang');
      await _tap(tester, 'plan-yearly');
      expect(find.text(W(lang).payYear), findsOneWidget);
      await _save(tester, en ? '04-paywall-yearly-en' : null);
      await _back(tester); // the Back gesture closes it, straight to Today
      expect(_k('tab-0'), findsOneWidget);

      await _save(tester, '05-today-free-$lang');
      await _tap(tester, 'best-time-locked');
      expect(find.text(W(lang).headBestTime), findsOneWidget);
      await _save(tester, '06-paywall-best-time-$lang');
      await _tap(tester, 'paywall-close');

      // the rest of the free app
      await _tap(tester, 'tab-1');
      await _tap(tester, 'tab-3');
      await _tap(tester, 'tab-4');
      await _tap(tester, 'tab-0');
      await tester.dragUntilVisible(_k('explore-tile-muhurta'), find.byType(ListView).first, const Offset(0, -200));
      await _tap(tester, 'explore-tile-muhurta');
      await _save(tester, null);
      await _back(tester);
      await tester.drag(find.byType(ListView).first, const Offset(0, 3000));
      await _wait(tester);
      await _tap(tester, 'open-calendar');
      await _save(tester, null);
      await _back(tester);

      // Dhruv: three on the first day, then the card
      await _tap(tester, 'tab-2');
      for (final q in en ? ['Should I start the new project?', 'Should I ask for a raise?'] : ['क्या नया काम शुरू करूँ?', 'क्या वेतन बढ़ाने को कहूँ?']) {
        await tester.enterText(_k('ask-input'), q);
        await _tap(tester, 'ask-send');
      }
      expect(_k('ask-input'), findsNothing);
      FocusManager.instance.primaryFocus?.unfocus();
      await _wait(tester);
      await _save(tester, '07-dhruv-limit-$lang');
      await _tap(tester, 'ask-premium');
      expect(find.text(W(lang).headLimit), findsOneWidget);
      await _save(tester, null);

      // buy, then the charge date, day 5 and cancelling
      await _pay(tester);
      await _tap(tester, 'tab-4');
      expect(find.text(W(lang).nextMonthly(DateTime(2027, 1, 8))), findsOneWidget);
      await _save(tester, en ? '09-me-trial-en' : null);
      await _tap(tester, 'preview-strip');
      await _tap(tester, 'menu-day5');
      await _save(tester, en ? '10-day5-reminder-en' : null);
      await _tap(tester, 'reminder');
      await _tap(tester, 'manage-subscription');
      await _tap(tester, 'play-cancel');
      expect(find.text(W(lang).cancelled(DateTime(2027, 1, 8))), findsOneWidget);
      await tester.drag(find.byType(ListView).last, const Offset(0, 3000));
      await _wait(tester);
      await _save(tester, en ? '14-me-cancelled-en' : null);
      await _tap(tester, 'preview-strip');
      await _tap(tester, 'menu-skip');
      expect(_k('me-trial'), findsNothing);
      await _tap(tester, 'preview-strip');
      await _tap(tester, 'menu-restart');
      expect(_k('choose-ad-en'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('trial ad walk $lang', (tester) async {
      await _start(tester, ad: true, lang: lang);
      await _firstVisit(tester, lang);
      expect(_k('continue-free'), findsNothing);
      expect(find.textContaining(lang == 'en' ? 'free version' : 'मुफ़्त वर्शन'), findsNothing);
      expect(find.textContaining(W(lang).optionalLine), findsNothing); // the locked version does not
      await _save(tester, '11-ad-paywall-$lang');
      await _tap(tester, 'paywall-close');

      expect(_k('locked-trial'), findsOneWidget);
      expect(_k('tab-0'), findsNothing);
      await _save(tester, '12-ad-locked-$lang');
      await _back(tester);
      expect(_k('locked-trial'), findsOneWidget); // no way out
      expect(_k('see-dates'), findsNothing);
      await _tap(tester, 'locked-chart');
      await _save(tester, '13-ad-chart-only-$lang');
      await _tap(tester, 'chart-trial');
      await _tap(tester, 'paywall-close');
      await _back(tester);
      await _tap(tester, 'locked-trial');
      await _pay(tester);

      expect(_k('tab-0'), findsOneWidget); // everything is open
      await _tap(tester, 'tab-4');
      expect(_k('me-trial'), findsOneWidget);
      await _tap(tester, 'manage-subscription');
      await _tap(tester, 'play-cancel');
      await _tap(tester, 'preview-strip');
      await _tap(tester, 'menu-skip');
      expect(_k('locked-trial'), findsOneWidget); // cancelled and over: locked again
      await _end(tester);
    });
  }

  // A small phone: nothing may overflow on the way through.
  for (final (ad, lang) in [(false, 'hi'), (true, 'en')]) {
    testWidgets('small phone ${ad ? 'trial ad' : 'organic'} $lang', (tester) async {
      await _start(tester, ad: ad, lang: lang, size: const Size(360, 720));
      await _firstVisit(tester, lang);
      await _save(tester, null);
      await _tap(tester, 'paywall-close');
      await _save(tester, null);
      if (ad) {
        await _tap(tester, 'locked-chart');
        await _save(tester, null);
      } else {
        await _tap(tester, 'best-time-locked');
        await _save(tester, null);
      }
      await _end(tester);
    });
  }

  testWidgets('yearly is charged today', (tester) async {
    await _start(tester, ad: false, lang: 'en');
    await _firstVisit(tester, 'en');
    await _tap(tester, 'plan-yearly');
    await _pay(tester);
    await _tap(tester, 'tab-4');
    expect(find.text(const W('en').nextYearly), findsOneWidget);
    await _end(tester);
  });

  testWidgets('another headline: more good dates', (tester) async {
    await _start(tester, ad: false, lang: 'en');
    await _firstVisit(tester, 'en');
    await _tap(tester, 'paywall-close');
    previewPaywall!(tester.element(_k('tab-0')), 'calendar');
    await _wait(tester);
    expect(find.text(const W('en').headDates), findsOneWidget);
    await _save(tester, '08-paywall-good-dates-en');
    await _end(tester);
  });
}
