import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

List<MethodCall> mockPlatform() {
  final calls = <MethodCall>[];
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    calls.add(call);
    return null;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
  return calls;
}

int exits(List<MethodCall> calls) => calls.where((c) => c.method == 'SystemNavigator.pop').length;

Future<void> pressBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pump();
}

void main() {
  testWidgets('five tabs switch screens', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4});
    expect(find.text('Today'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('tab-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('chart-add-birth')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('tab-2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ask-input')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('tab-4')));
    await tester.pumpAndSettle();
    expect(find.text('Language'), findsOneWidget);
  });

  testWidgets('switching language on Me persists and relabels the tabs', (tester) async {
    final api = await pumpApp(tester, prefs: {'rashi': 4});
    await tester.tap(find.byKey(const ValueKey('tab-4')));
    await tester.pumpAndSettle();
    await tapKey(tester, const ValueKey('lang-hi'));
    expect(find.text('भाषा'), findsOneWidget);
    expect(find.text('कुंडली'), findsOneWidget); // the Chart tab label
    await tester.tap(find.byKey(const ValueKey('tab-0')));
    await tester.pumpAndSettle();
    expect(api.calls.last.lang, 'hi'); // Today re-fetched in Hindi
  });

  testWidgets('the Me tab has no Moon sign picker: the sign is worked out from the birth details', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4});
    await tester.tap(find.byKey(const ValueKey('tab-4')));
    await tester.pumpAndSettle();
    expect(find.text('Language'), findsOneWidget); // the Me tab is showing
    expect(find.byKey(const ValueKey('rashi-4')), findsNothing);
    expect(find.text('Moon sign'), findsNothing);
    expect(find.text('Aries'), findsNothing);
  });

  testWidgets('first back on Today shows the exit message; a second back within 2 seconds exits', (tester) async {
    final calls = mockPlatform();
    await pumpApp(tester, prefs: {'rashi': 4});
    await pressBack(tester);
    expect(find.text('Press back again to exit'), findsOneWidget);
    expect(exits(calls), 0);

    await tester.pump(const Duration(milliseconds: 500));
    await pressBack(tester);
    expect(exits(calls), 1);
  });

  testWidgets('the exit message is in Hindi when the app is', (tester) async {
    mockPlatform();
    await pumpApp(tester, prefs: {'rashi': 4, 'lang': 'hi'});
    await pressBack(tester);
    expect(find.text('बाहर निकलने के लिए दोबारा बैक दबाएँ'), findsOneWidget);
  });

  testWidgets('a second back after two seconds is a fresh first back, not an exit', (tester) async {
    final calls = mockPlatform();
    await pumpApp(tester, prefs: {'rashi': 4});
    await pressBack(tester);
    expect(find.text('Press back again to exit'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2, milliseconds: 100));

    await pressBack(tester);
    expect(exits(calls), 0);
    expect(find.text('Press back again to exit'), findsOneWidget);
  });

  testWidgets('back on another tab returns to Today first, without the exit message', (tester) async {
    final calls = mockPlatform();
    await pumpApp(tester, prefs: {'rashi': 4});
    await tester.tap(find.byKey(const ValueKey('tab-4')));
    await tester.pumpAndSettle();
    expect(find.text('Language'), findsOneWidget);

    await pressBack(tester);
    await tester.pumpAndSettle();
    expect(find.text('Language'), findsNothing);
    expect(find.text('Press back again to exit'), findsNothing);
    expect(exits(calls), 0);

    await pressBack(tester);
    expect(find.text('Press back again to exit'), findsOneWidget);
    expect(exits(calls), 0);
  });

  testWidgets('pushed pages and dialogs close on back without the exit message', (tester) async {
    final calls = mockPlatform();
    await pumpApp(tester, prefs: {'rashi': 4});
    final navigator = Navigator.of(tester.element(find.byType(Scaffold).first));
    navigator.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('Pushed page'))));
    await tester.pumpAndSettle();
    expect(find.text('Pushed page'), findsOneWidget);
    await pressBack(tester);
    await tester.pumpAndSettle();
    expect(find.text('Pushed page'), findsNothing);
    expect(find.text('Press back again to exit'), findsNothing);
    expect(exits(calls), 0);

    showDialog<void>(context: tester.element(find.byType(Scaffold).first), builder: (_) => const AlertDialog(content: Text('Open dialog')));
    await tester.pumpAndSettle();
    expect(find.text('Open dialog'), findsOneWidget);
    await pressBack(tester);
    await tester.pumpAndSettle();
    expect(find.text('Open dialog'), findsNothing);
    expect(find.text('Press back again to exit'), findsNothing);
    expect(exits(calls), 0);
  });
}
