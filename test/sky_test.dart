import 'package:astrodaily/core/theme/starry_background.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the sky keeps its size when the keyboard opens, so it does not squeeze', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: StarryBackground(child: TextField()))));
    final closed = tester.getSize(find.byKey(const ValueKey('sky')));
    expect(closed.height, 800); // 2400 px at 3x

    tester.view.viewInsets = const FakeViewPadding(bottom: 900); // a keyboard 300 logical pixels tall
    await tester.pump();
    expect(tester.getSize(find.byType(StarryBackground)).height, 500, reason: 'the screen above the keyboard is shorter');
    expect(tester.getSize(find.byKey(const ValueKey('sky'))), closed, reason: 'but the sky is the same size as before');
    expect(tester.getTopLeft(find.byKey(const ValueKey('sky'))).dy, 0); // and stays pinned to the top
  });

  testWidgets('with a bottom bar like the real app, the sky still keeps its size when the keyboard opens and closes', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: StarryBackground(child: TextField()), bottomNavigationBar: SizedBox(height: 70)),
    ));
    final closed = tester.getSize(find.byKey(const ValueKey('sky')));
    expect(closed.height, 730); // 800 minus the 70 bar

    tester.view.viewInsets = const FakeViewPadding(bottom: 900); // a 300 dp keyboard
    await tester.pump();
    expect(tester.getSize(find.byKey(const ValueKey('sky'))), closed, reason: 'opening the keyboard must not move the stars');

    tester.view.resetViewInsets();
    await tester.pump();
    expect(tester.getSize(find.byKey(const ValueKey('sky'))), closed, reason: 'and neither must closing it');
  });
}
