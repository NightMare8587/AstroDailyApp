import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';

/// The Today screen's type scale: four sizes only (26 hero, 16 title, 14 body, 12 caption).
class TodayType {
  static const hero = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w800,
    height: 1.2,
    letterSpacing: -.26,
  );
  static const title = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    height: 1.25,
  );
  static const body = TextStyle(fontSize: 14, height: 1.45, color: Night.muted);
  static const bodyStrong = TextStyle(
    fontSize: 14,
    height: 1.45,
    color: Night.text,
  );
  static const caption = TextStyle(
    fontSize: 12,
    height: 1.35,
    color: Night.muted,
  );
  static const label = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.2,
  );
}

/// Spacing: 8 inside a group, 16 between related things, 24 between groups.
class Gap {
  static const double s = 8;
  static const double m = 16;
  static const double l = 24;
}

/// The one card surface the screen uses: a tone of the night, one radius, one padding, no outline.
class TodayCard extends StatelessWidget {
  const TodayCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(Gap.m),
  });
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Night.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// The glowing premium button: the same deep glow as the app's Premium button, white text.
class GlowButton extends StatelessWidget {
  const GlowButton({
    super.key,
    required this.label,
    required this.onTap,
    this.fontWeight = FontWeight.w700,
    this.fontSize = 14,
    this.verticalPadding = 12,
  });
  final String label;
  final VoidCallback onTap;
  final double fontSize, verticalPadding;
  final FontWeight fontWeight;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: Night.glowDeep,
          borderRadius: BorderRadius.circular(99),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(vertical: verticalPadding),
            alignment: Alignment.center,
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: fontWeight,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A light pill button (the "Remind me" kind): the text colour on the screen's own light tone.
class LightPillButton extends StatelessWidget {
  const LightPillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.done = false,
    this.fontWeight = FontWeight.w700,
  });
  final String label;
  final VoidCallback? onTap;
  final bool done;
  final FontWeight fontWeight;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: done ? Night.surfaceRaised : Night.text,
      borderRadius: BorderRadius.circular(99),
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 12),
          alignment: Alignment.center,
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: fontWeight,
              color: done ? Night.teal : Night.night950,
            ),
          ),
        ),
      ),
    );
  }
}
