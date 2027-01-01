import 'dart:io';
import 'dart:ui' as ui;

import 'package:astrodaily/core/theme/theme.dart';
import 'package:astrodaily/preview/paywall.dart';
import 'package:astrodaily/preview/paywall_route.dart';
import 'package:astrodaily/preview/words.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'screens_test.dart' show loadFonts;

/// The build 26 paywall: both offers, both corners. A test has no video player, so these also check the still frame
/// that stands in. SHOTS=/folder saves the pictures.
final _out = Platform.environment['SHOTS'] ?? '';

Future<void> _pump(WidgetTester tester, String lang, Size size, {bool trial = true, bool yearly = false, double text = 1, String source = ''}) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = size * 2;
  final pad = size.height > 700 ? const FakeViewPadding(top: 52, bottom: 24) : const FakeViewPadding(top: 48);
  tester.view.padding = pad;
  tester.view.viewPadding = pad;
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(),
      debugShowCheckedModeBanner: false,
      locale: Locale(lang),
      supportedLocales: const [Locale('en'), Locale('hi')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)),
        child: child!,
      ),
      home: PreviewPaywall(lang: lang, headline: headlineFor(source), trial: trial, yearly: yearly, onClose: () {}, onBuy: () {}),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
  for (final e in find.byType(Image).evaluate().toList()) {
    await tester.runAsync(() => precacheImage((e.widget as Image).image, e));
  }
  await tester.pump(const Duration(milliseconds: 300));
}

double _scroll(WidgetTester tester) => tester.state<ScrollableState>(find.byType(Scrollable).first).position.maxScrollExtent;

void main() {
  for (final lang in ['en', 'hi']) {
    testWidgets('paywall $lang', (tester) async {
      await tester.runAsync(loadFonts);
      await initializeDateFormatting();
      debugDisableShadows = false;
      trialStart = DateTime(2027, 1, 1);
      addTearDown(tester.view.reset);
      for (final (size, suffix) in [(const Size(393, 852), ''), (const Size(360, 640), '-360x640')]) {
        for (final (name, trial, yearly) in [('ad', true, false), ('organic-monthly', false, false), ('organic-yearly', false, true)]) {
          {
            await _pump(tester, lang, size, trial: trial, yearly: yearly);
            expect(find.textContaining(lang == 'en' ? 'plan' : 'प्लान'), findsNothing); // no switch between plans
            // The picture reaches the bottom of its box, so it fades out there with the sound button on it.
            final box = tester.getRect(find.byKey(const ValueKey('paywall-clip')));
            final picture = tester.getRect(find.descendant(of: find.byKey(const ValueKey('paywall-clip')), matching: find.byType(Image)));
            expect(picture.bottom, greaterThanOrEqualTo(box.bottom - .5));
            expect(tester.takeException(), isNull);
            expect(_scroll(tester), 0);
            expect(tester.getSize(find.byKey(const ValueKey('paywall-close'))).shortestSide, greaterThanOrEqualTo(48));
            expect(tester.getBottomLeft(find.byKey(const ValueKey('offer-line'))).dy, lessThanOrEqualTo(size.height));
            if (_out.isNotEmpty) {
              await tester.runAsync(() async {
                final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
                final image = await layer.toImage(Offset.zero & tester.view.physicalSize);
                final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
                File('$_out/26-paywall-$name-$lang$suffix.png').writeAsBytesSync(bytes!.buffer.asUint8List());
                image.dispose();
              });
            }
          }
        }
      }
      // Every title has its own line under it, and that line is one line on a narrow phone.
      for (final source in ['', 'best_time', 'calendar', 'ask_limit', 'chart_premium', 'ask_voice']) {
        await _pump(tester, lang, const Size(360, 640), source: source);
        final line = tester.renderObject<RenderParagraph>(find.byKey(const ValueKey('paywall-sub')));
        final tops = line.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: line.text.toPlainText().length)).map((b) => b.top.round() ~/ 10).toSet();
        expect(tops.length, 1, reason: '"${line.text.toPlainText()}" wraps');
        expect(_scroll(tester), 0, reason: source);
      }
      await _pump(tester, lang, const Size(360, 640), text: 1.3);
      expect(tester.takeException(), isNull, reason: 'large text');
      for (final key in ['buy', 'offer-line']) {
        expect(tester.getBottomLeft(find.byKey(ValueKey(key))).dy, lessThanOrEqualTo(640), reason: key);
      }
      debugDisableShadows = true;
    });
  }
}
