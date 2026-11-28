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
}
