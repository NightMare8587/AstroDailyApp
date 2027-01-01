import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';

/// The app's one solid Premium action button: same gradient, height, radius and type everywhere.
class PremiumButton extends StatelessWidget {
  const PremiumButton({
    super.key,
    required this.label,
    required this.onTap,
    this.busy = false,
    this.loading = false,
    this.content,
    this.actionKey,
  });

  final String label;
  final VoidCallback? onTap;
  final bool busy;
  final bool loading;
  final Widget? content;
  final Key? actionKey;

  static const double height = 54;
  static const double radius = 99;
  static const TextStyle textStyle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w800,
    color: Colors.white,
  );

  @override
  Widget build(BuildContext context) {
    final child = busy
        ? const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
          )
        : content ??
            Text(
              label,
              textAlign: TextAlign.center,
              style: textStyle,
            );
    return Opacity(
      opacity: onTap == null && !busy && !loading ? .45 : 1,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: Night.glowDeep,
            borderRadius: BorderRadius.circular(radius),
          ),
          child: InkWell(
            key: actionKey,
            borderRadius: BorderRadius.circular(radius),
            onTap: busy ? null : onTap,
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: height),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
