import 'package:flutter/material.dart';

import 'tokens.dart';

/// How each "For today" card looks, in the app and on the home-screen widget.
const dailyIcons = <String, (IconData, Color)>{
  'good_time': (Icons.schedule_rounded, Night.teal),
  'food': (Icons.no_meals_rounded, Night.gold),
  'travel': (Icons.explore_outlined, Night.cyan),
  'hair': (Icons.content_cut_rounded, Night.rose),
};

/// The colours to wear, by the server's key.
const wearColours = <String, Color>{
  'orange': Color(0xFFF28A2E),
  'white': Color(0xFFF7F5EE),
  'red': Color(0xFFD5302F),
  'green': Color(0xFF2E9E5B),
  'yellow': Color(0xFFF7C940),
  'dark_blue': Color(0xFF1F2F6B),
};

/// Around a swatch, so that dark blue is still seen on the night.
const swatchEdge = Color(0x40FFFFFF);
