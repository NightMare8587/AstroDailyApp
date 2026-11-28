import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tokens.dart';

/// The gradient along a score ring that starts at 12 o'clock and runs [sweep] radians clockwise.
///
/// The colours run across the arc itself, from the first to the last. A round cap sticks out half a stroke past each
/// end, so the gradient starts and ends a cap earlier and later: otherwise the cap in front of the start falls outside
/// the gradient and takes the colour of the far end (a pink blob next to blue).
SweepGradient scoreRingGradient({required double radius, required double strokeWidth, required double sweep}) {
  const start = -math.pi / 2;
  final cap = (strokeWidth / 2) / radius;
  // A sweep gradient only takes angles from 0 up, so it is built from 0 and turned into place.
  return SweepGradient(
    startAngle: 0,
    endAngle: math.min(sweep + 2 * cap, 2 * math.pi),
    colors: const [Night.cyan, Color(0xFF7B5CFF), Night.pink],
    transform: GradientRotation(start - cap),
  );
}
