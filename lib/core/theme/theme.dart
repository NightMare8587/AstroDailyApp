import 'package:flutter/material.dart';

import 'tokens.dart';

/// Manrope for English; Devanagari glyphs fall back to Noto Sans Devanagari. Both ship in assets/fonts, so every
/// weight resolves to a real file (no network, no system-font surprises).
const _family = 'Manrope';
const _fallback = ['NotoSansDevanagari'];

ThemeData buildTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    fontFamily: _family,
    fontFamilyFallback: _fallback,
  );
  final text = base.textTheme
      .apply(bodyColor: Night.text, displayColor: Night.text, fontFamily: _family)
      .copyWith(
        bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.5),
        bodySmall: base.textTheme.bodySmall?.copyWith(height: 1.5, color: Night.muted),
        titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        labelLarge: base.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      );
  return base.copyWith(
    scaffoldBackgroundColor: Night.night950,
    colorScheme: const ColorScheme.dark(
      surface: Night.surface,
      primary: Night.violet,
      secondary: Night.pink,
      onSurface: Night.text,
    ),
    textTheme: text,
    dividerColor: Night.line,
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
