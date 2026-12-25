import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';

class PriceShimmer extends StatefulWidget {
  const PriceShimmer({super.key, required this.width, required this.height});

  final double width, height;

  @override
  State<PriceShimmer> createState() => _PriceShimmerState();
}

class _PriceShimmerState extends State<PriceShimmer>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1250),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _animation.stop();
    } else if (!_animation.isAnimating) {
      _animation.repeat();
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disabled = MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, _) {
          final sweep = -2 + _animation.value * 4;
          return DecoratedBox(
            decoration: BoxDecoration(
              color: Night.surfaceRaised,
              borderRadius: BorderRadius.circular(8),
              gradient: disabled
                  ? null
                  : LinearGradient(
                      begin: Alignment(sweep - 1, 0),
                      end: Alignment(sweep + 1, 0),
                      colors: const [
                        Night.surfaceRaised,
                        Night.violetGlow,
                        Night.surfaceRaised,
                      ],
                    ),
            ),
            child: SizedBox(width: widget.width, height: widget.height),
          );
        },
      ),
    );
  }
}
