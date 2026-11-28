import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:astrodaily/core/theme/ring_gradient.dart';
import 'package:astrodaily/core/theme/tokens.dart';
import 'package:astrodaily/features/today/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the gradient starts a cap before the arc and ends a cap after it, so the round caps get real colours', () {
    final g = scoreRingGradient(radius: 46, strokeWidth: 9, sweep: math.pi * 2 * .8);
    final cap = 4.5 / 46;
    expect((g.transform! as GradientRotation).radians, closeTo(-math.pi / 2 - cap, 1e-9)); // turned to start a cap before 12 o'clock
    expect(g.startAngle, 0);
    expect(g.endAngle, closeTo(math.pi * 2 * .8 + 2 * cap, 1e-9)); // and to end a cap after the arc
    expect(g.colors.first, Night.cyan);
    expect(g.colors.last, Night.pink);
  });

  test('a full ring never goes round more than once', () {
    final g = scoreRingGradient(radius: 46, strokeWidth: 9, sweep: math.pi * 2);
    expect(g.endAngle, lessThanOrEqualTo(math.pi * 2 + 1e-9));
  });

  testWidgets('on screen the round cap at the start is the start colour, not the end colour', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(backgroundColor: Colors.black, body: Center(child: RepaintBoundary(key: key, child: const ScoreRing(score: 4, label: 'x')))),
    ));
    final img = await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 4);
      return (image, (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!);
    });
    final (image, bytes) = img!;
    Color at(double x, double y) {
      final px = (x * 4).round(), py = (y * 4).round();
      final i = (py * image.width + px) * 4;
      return Color.fromARGB(bytes.getUint8(i + 3), bytes.getUint8(i), bytes.getUint8(i + 1), bytes.getUint8(i + 2));
    }

    // The ring is 108 wide with the arc inset 8 and 9 thick, so at 12 o'clock it spans y = 3.5..12.5 on x = 54.
    // Two pixels left of 12 o'clock is the round cap sticking out before the start.
    final cap = at(52, 8), right = at(58, 8);
    // Colour channels are 0..1. The pink end colour has a high red part (about .94); the start of the arc is cool.
    expect(cap.r, lessThan(.7), reason: 'the cap in front of the start must not be the pink end colour: $cap');
    expect((cap.r - right.r).abs(), lessThan(.2), reason: 'no colour jump across 12 o\'clock: $cap vs $right');
    image.dispose();
  });
}
