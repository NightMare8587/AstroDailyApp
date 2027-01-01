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

/// The chosen paywall, with the clip on top. A test has no video player, so these also check the still frame that
/// stands in. SHOTS=/folder saves the pictures.
final _out = Platform.environment['SHOTS'] ?? '';

Future<void> _pump(WidgetTester tester, String lang, Size size, {bool yearly = false, bool optional = false, double stillAt = 3, double text = 1, String source = '', PaywallLayout layout = PaywallLayout.one}) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = size * 2;
  final pad = size.height > 700 ? const FakeViewPadding(top: 52, bottom: 24) : const FakeViewPadding(top: 48);
  tester.view.padding = pad;
  tester.view.viewPadding = pad;
  await tester.pumpWidget(MaterialApp(
    theme: buildTheme(),
    debugShowCheckedModeBanner: false,
    locale: Locale(lang),
    supportedLocales: const [Locale('en'), Locale('hi')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)), child: child!),
    home: PreviewPaywall(lang: lang, layout: layout, source: source, headline: headlineFor(source), yearly: yearly, optional: optional, stillAt: stillAt, onPlan: (_) {}, onClose: () {}, onBuy: () {}),
  ));
  await tester.pump(const Duration(milliseconds: 300));
  for (final e in find.byType(Image).evaluate().toList()) {
    await tester.runAsync(() => precacheImage((e.widget as Image).image, e));
  }
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _save(WidgetTester tester, String name) async {
  if (_out.isEmpty) return;
  await tester.runAsync(() async {
    final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
    final image = await layer.toImage(Offset.zero & tester.view.physicalSize);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_out/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  for (final (layout, lang) in [for (final l in [PaywallLayout.video, PaywallLayout.one]) for (final x in ['en', 'hi']) (l, x)]) {
    testWidgets('paywall ${layout.name} $lang', (tester) async {
      await tester.runAsync(loadFonts);
      await initializeDateFormatting();
      debugDisableShadows = false;
      trialStart = DateTime(2027, 1, 1);
      addTearDown(tester.view.reset);
      for (final (size, suffix) in [(const Size(393, 852), ''), (const Size(360, 640), '-360x640')]) {
        for (final (name, yearly, at, optional) in [
          ('organic', false, 3.0, false),
          ('organic-app', false, 9.9, false),
          ('yearly', true, 3.0, false),
          if (layout == PaywallLayout.one) ('optional', false, 3.0, true),
        ]) {
          await _pump(tester, lang, size, layout: layout, yearly: yearly, optional: optional, stillAt: at);
          expect(tester.takeException(), isNull, reason: '$name $size');
          // The only way out is the cross: there from the first frame and big enough.
          final cross = tester.getSize(find.byKey(const ValueKey('paywall-close')));
          expect(cross.shortestSide, greaterThanOrEqualTo(48));
          expect(tester.getBottomLeft(find.byKey(const ValueKey('buy'))).dy, lessThanOrEqualTo(size.height));
          final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first).position.maxScrollExtent;
          expect(scroll, 0, reason: '$name scrolls by $scroll at $size');
          await _save(tester, optional ? '24-paywall-optional-line-$lang$suffix' : layout == PaywallLayout.one ? '23-paywall-one-offer-$lang${name == 'organic' ? '' : '-$name'}$suffix' : '22-paywall-video-$name-$lang$suffix');
        }
      }
      // Every title has its own line under it, and that line is one line on a narrow phone.
      for (final source in ['', 'best_time', 'calendar', 'ask_limit', 'chart_premium', 'ask_voice']) {
        await _pump(tester, lang, const Size(360, 640), layout: layout, source: source);
        final line = tester.renderObject<RenderParagraph>(find.byKey(const ValueKey('paywall-sub')));
        final tops = line.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: line.text.toPlainText().length)).map((b) => b.top.round() ~/ 10).toSet();
        expect(tops.length, 1, reason: '"${line.text.toPlainText()}" wraps');
        expect(tester.state<ScrollableState>(find.byType(Scrollable).first).position.maxScrollExtent, 0, reason: source);
      }
      await _pump(tester, lang, const Size(360, 640), layout: layout, optional: true, text: 1.3);
      expect(tester.takeException(), isNull, reason: 'large text');
      for (final key in ['buy', 'paywall-close']) {
        expect(tester.getBottomLeft(find.byKey(ValueKey(key))).dy, lessThanOrEqualTo(640), reason: key);
      }
      debugDisableShadows = true;
    });
  }
}
