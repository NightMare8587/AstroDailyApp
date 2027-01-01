import 'package:flutter/material.dart';

/// The "Night" palette approved on 2026-11-28. Every color in the app comes from here.
class Night {
  static const chatMine = Color(0xFF372B84);
  static const night950 = Color(0xFF07061A);
  static const dusk = Color(0xFF12102E);
  static const indigo = Color(0xFF231A63);
  static const violetGlow = Color(0xFF3A2B93);
  static const surface = Color(0xFF17152F);
  static const surfaceRaised = Color(0xFF211F40);
  static const text = Color(0xFFF5F4FF);
  static const muted = Color(0xFF9B98C2);
  static const line = Color(0x17FFFFFF); // white at 9%

  static const pink = Color(0xFFF0328C);
  static const blue = Color(0xFF2F8CFF);
  static const violet = Color(0xFF8B5CF6);
  static const teal = Color(0xFF2DD4BF);
  static const gold = Color(0xFFF6B94A);
  static const rose = Color(0xFFFF6B88);
  static const cyan = Color(0xFF5BD6FF);

  /// The signature glow: the score ring, the active tab, your chat bubbles. Nothing else.
  static const glow = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [cyan, Color(0xFF7B5CFF), pink],
    stops: [0, .52, 1],
  );

  /// The same glow, deeper, for surfaces that carry white text (your chat bubbles, the Premium button): every part
  /// of it keeps white text readable (contrast 5.4 or better).
  static const glowDeep = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF1E6AD8), Color(0xFF6446E6), Color(0xFFD01C78)],
    stops: [0, .52, 1],
  );

  /// One color per life area (keys come from the API).
  static const areaColors = <String, Color>{
    'career': blue,
    'money': gold,
    'relationships': pink,
    'health': teal,
    'mind': violet,
  };

  static Color areaColor(String key) => areaColors[key] ?? violet;
}
