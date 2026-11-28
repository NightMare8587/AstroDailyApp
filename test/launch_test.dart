import 'package:astrodaily/core/config.dart';
import 'package:astrodaily/features/auth/launch_screen.dart';
import 'package:astrodaily/features/legal/legal_web_page.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Stands in for the real web view (which needs a phone): shows what it was asked to open.
Widget fakePage(String title, String url) => Scaffold(
      appBar: AppBar(title: Text(title, key: const ValueKey('page-title'))),
      body: Text(url, key: const ValueKey('page-url')),
    );

/// Taps the linked words inside the footer sentence by running their tap handler.
void tapLink(WidgetTester tester, String words) {
  final rich = tester.widget<Text>(find.byKey(const ValueKey('legal-note')));
  TapGestureRecognizer? found;
  rich.textSpan!.visitChildren((span) {
    if (span is TextSpan && span.text == words) found = span.recognizer as TapGestureRecognizer?;
    return true;
  });
  expect(found, isNotNull, reason: 'no link named "$words"');
  found!.onTap!();
}

void main() {
  group('the Terms and Privacy line', () {
    Future<void> openLaunch(WidgetTester tester, {Map<String, Object> prefs = const {}}) async {
      await pumpAuthApp(tester, prefs: prefs, overrides: [legalPageBuilderProvider.overrideWithValue(fakePage)]);
    }

    testWidgets('reads as one sentence under the Google button', (tester) async {
      await openLaunch(tester);
      final note = tester.widget<Text>(find.byKey(const ValueKey('legal-note')));
      expect(note.textSpan!.toPlainText(), 'By continuing you agree to our Terms and Conditions and Privacy Policy.');
      // it sits below the button
      expect(tester.getTopLeft(find.byKey(const ValueKey('legal-note'))).dy, greaterThan(tester.getBottomLeft(find.byKey(const ValueKey('sign-in'))).dy));
    });

    testWidgets('Terms and Conditions opens the terms page, and back returns to sign-in', (tester) async {
      await openLaunch(tester);
      tapLink(tester, 'Terms and Conditions');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('page-title')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const ValueKey('page-title'))).data, 'Terms and Conditions');
      expect(tester.widget<Text>(find.byKey(const ValueKey('page-url'))).data, AppConfig.termsUrl);
      expect(AppConfig.termsUrl, endsWith('/legal/terms'));
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('sign-in')), findsOneWidget);
    });

    testWidgets('Privacy Policy opens the privacy page', (tester) async {
      await openLaunch(tester);
      tapLink(tester, 'Privacy Policy');
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.byKey(const ValueKey('page-title'))).data, 'Privacy Policy');
      expect(tester.widget<Text>(find.byKey(const ValueKey('page-url'))).data, AppConfig.privacyUrl);
      expect(AppConfig.privacyUrl, endsWith('/legal/privacy'));
    });

    testWidgets('the line is in Hindi when the phone is, and its links still open the right pages', (tester) async {
      await openLaunch(tester, prefs: {'lang': 'hi'});
      final note = tester.widget<Text>(find.byKey(const ValueKey('legal-note')));
      expect(note.textSpan!.toPlainText(), 'जारी रखकर आप हमारी शर्तें और नियम और गोपनीयता नीति से सहमत होते हैं।');
      tapLink(tester, 'गोपनीयता नीति');
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.byKey(const ValueKey('page-title'))).data, 'गोपनीयता नीति');
      expect(tester.widget<Text>(find.byKey(const ValueKey('page-url'))).data, AppConfig.privacyUrl);
    });
  });

  group('the zodiac name under the icons', () {
    // While one name fades into the next, each word must stay at the left edge. If a short word (Leo) is centred
    // in the width of the longer one (Cancer) it appears in the middle and then jumps left when the fade ends.
    testWidgets('a short name stays at the left edge while it fades in', (tester) async {
      await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: Scaffold(body: Padding(padding: EdgeInsets.all(24), child: ZodiacRow(animate: true, hindi: false))))));
      await tester.pump(const Duration(milliseconds: 3200 + 1100 * 3 + 10)); // Cancer is lit
      await tester.pump(const Duration(milliseconds: 600));
      final left = tester.getTopLeft(find.text('Cancer')).dx;

      await tester.pump(const Duration(milliseconds: 1100)); // Leo starts to fade in, Cancer out
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Leo'), findsOneWidget);
      expect(find.text('Cancer'), findsOneWidget); // both are on screen mid-fade
      expect(tester.getTopLeft(find.text('Leo')).dx, left, reason: 'Leo must not start in the middle');
      expect(tester.getTopLeft(find.text('Cancer')).dx, left);

      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.getTopLeft(find.text('Leo')).dx, left, reason: 'and must not jump when the fade ends');
      await tester.pumpWidget(const SizedBox()); // stops the timers
    });
  });
}
