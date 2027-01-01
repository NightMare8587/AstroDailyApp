import 'dart:io';
import 'dart:ui' as ui;

import 'package:astrodaily/preview/paywall.dart';
import 'package:astrodaily/preview/paywall_route.dart';
import 'package:astrodaily/preview/words.dart';
import 'package:astrodaily/core/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'screens_test.dart' show loadFonts;

/// The three build 26 paywall layouts. SHOTS=/folder saves them; REPORT=1 prints every size and weight on screen.
final _out = Platform.environment['SHOTS'] ?? '';

void main() {
  const names = {PaywallLayout.quiet: 'A', PaywallLayout.product: 'B', PaywallLayout.story: 'C', PaywallLayout.chat: 'B2'};
  for (final (layout, source) in [for (final l in PaywallLayout.values) (l, ''), (PaywallLayout.chat, 'best_time')]) {
    for (final lang in ['en', 'hi']) {
      testWidgets('paywall ${names[layout]} $source $lang large text keeps the button in sight', (tester) async {
        await tester.runAsync(loadFonts);
        await initializeDateFormatting();
        addTearDown(tester.view.reset);
        tester.view.devicePixelRatio = 2;
        tester.view.physicalSize = const Size(720, 1280);
        tester.view.padding = tester.view.viewPadding = const FakeViewPadding(top: 48);
        await tester.pumpWidget(MaterialApp(
          theme: buildTheme(),
          locale: Locale(lang),
          supportedLocales: const [Locale('en'), Locale('hi')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)), child: child!),
          home: PreviewPaywall(lang: lang, layout: layout, source: source, headline: headlineFor(source), yearly: false, onPlan: (_) {}, onClose: () {}, onBuy: () {}),
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        for (final key in ['buy', 'paywall-close']) {
          expect(tester.getBottomLeft(find.byKey(ValueKey(key))).dy, lessThanOrEqualTo(640), reason: key);
        }
      });
    }
    for (final lang in ['en', 'hi']) {
      testWidgets('paywall ${names[layout]} $source $lang fits', (tester) async {
        await tester.runAsync(loadFonts);
        await initializeDateFormatting();
        debugDisableShadows = false;
        trialStart = DateTime(2027, 1, 1);
        addTearDown(tester.view.reset);
        for (final (size, suffix) in [(const Size(393, 852), ''), (const Size(360, 640), '-360x640')]) {
          for (final yearly in [false, true]) {
            tester.view.devicePixelRatio = 2;
            tester.view.physicalSize = size * 2;
            // A real small phone has a thin status bar and gesture line.
            final pad = suffix.isEmpty ? const FakeViewPadding(top: 52, bottom: 24) : const FakeViewPadding(top: 48, bottom: 0);
            tester.view.padding = pad;
            tester.view.viewPadding = pad;
            await tester.pumpWidget(MaterialApp(
              theme: buildTheme(),
              debugShowCheckedModeBanner: false,
              locale: Locale(lang),
              supportedLocales: const [Locale('en'), Locale('hi')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: PreviewPaywall(
                  lang: lang, layout: layout, source: source, headline: headlineFor(source), yearly: yearly, onPlan: (_) {}, onClose: () {}, onBuy: () {}),
            ));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            // The button and the free way out are on the screen without scrolling, and so is the small print.
            expect(tester.getBottomLeft(find.byKey(const ValueKey('buy'))).dy, lessThanOrEqualTo(size.height));
            final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first).position.maxScrollExtent;
            expect(scroll, 0, reason: 'scrolls by $scroll at $size yearly=$yearly');
            if (Platform.environment['REPORT'] == '1' && suffix.isEmpty && !yearly) {
              for (final t in tester.widgetList<RichText>(find.byType(RichText))) {
                final s = t.text.style;
                if (s?.fontFamily == 'MaterialIcons') continue;
                debugPrint('${names[layout]} $lang ${s?.fontSize} w${s?.fontWeight?.value} ${t.text.toPlainText()}');
              }
            }
            if (_out.isNotEmpty && (!yearly || suffix.isEmpty)) {
              await tester.runAsync(() async {
                final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
                final image = await layer.toImage(Offset.zero & tester.view.physicalSize);
                final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
                File('$_out/${layout == PaywallLayout.chat ? '21' : '20'}-paywall-${names[layout]}${source.isEmpty ? '' : '-besttime'}-$lang${yearly ? '-yearly' : ''}$suffix.png').writeAsBytesSync(bytes!.buffer.asUint8List());
                image.dispose();
              });
            }
          }
        }
        debugDisableShadows = true;
      });
    }
  }
}
