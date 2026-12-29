import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'tokens.dart';

/// Keeps one sky behind the status bar and toolbar, with content below both.
class StarryScaffold extends StatelessWidget {
  const StarryScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions,
    this.bottomNavigationBar,
  });

  final Widget title;
  final Widget body;
  final List<Widget>? actions;
  final Widget? bottomNavigationBar;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Night.night950,
    extendBodyBehindAppBar: true,
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      title: title,
      actions: actions,
    ),
    body: StarryBackground(child: SafeArea(child: body)),
    bottomNavigationBar: bottomNavigationBar,
  );
}

/// Deep indigo sky with a violet glow at the top and a fixed scatter of faint stars.
class StarryBackground extends StatefulWidget {
  const StarryBackground({super.key, required this.child});
  final Widget child;

  @override
  State<StarryBackground> createState() => _StarryBackgroundState();
}

class _StarryBackgroundState extends State<StarryBackground> {
  /// The height this sky has with the keyboard closed.
  double? _closedHeight;

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    // When the keyboard opens the screen above it gets shorter, and a sky drawn to that height would squeeze: the
    // glow and the stars would slide and bunch up. So the sky keeps the height it has with the keyboard closed,
    // pinned to the top, and the keyboard simply covers the lower part.
    return LayoutBuilder(builder: (context, c) {
      // Read the keyboard from the window itself: the Scaffold has already taken it out of MediaQuery for its body.
      final view = View.of(context);
      final keyboard = view.viewInsets.bottom / view.devicePixelRatio;
      // Closed: this is the height (and it is remembered, so a turn of the phone is picked up). Open: use the
      // remembered one, because a bottom bar means "shorter height plus keyboard" is not the same as before.
      if (keyboard == 0) {
        _closedHeight = c.maxHeight;
      } else {
        _closedHeight ??= c.maxHeight + keyboard;
      }
      final height = _closedHeight!;
      return Stack(fit: StackFit.expand, children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: height,
          child: Stack(key: const ValueKey('sky'), fit: StackFit.expand, children: const [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Night.dusk, Night.night950],
                  stops: [0, .7],
                ),
              ),
            ),
            Positioned(
              top: -160,
              right: -120,
              child: SizedBox(
                width: 520,
                height: 420,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(colors: [Night.violetGlow, Color(0x003A2B93)]),
                  ),
                ),
              ),
            ),
            IgnorePointer(child: CustomPaint(painter: _Stars())),
          ]),
        ),
        // Ink (tiles, ripples) paints on the nearest Material. Without this it would paint on one behind the sky.
        Material(type: MaterialType.transparency, child: child),
      ]);
    });
  }
}

/// Only the stars, for a page that has its own picture behind them.
class StarField extends StatelessWidget {
  const StarField({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: const _Stars(), child: child);
}

class _Stars extends CustomPainter {
  const _Stars();

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = Random(7); // fixed seed: the sky never twinkles into a different shape
    final paint = Paint();
    for (var i = 0; i < 70; i++) {
      paint.color = Colors.white.withValues(alpha: .15 + rnd.nextDouble() * .4);
      canvas.drawCircle(
        Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height),
        .5 + rnd.nextDouble() * 1.1,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
