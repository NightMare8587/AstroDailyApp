import 'package:flutter/material.dart';

import '../../core/api/kundli.dart';
import '../../core/theme/tokens.dart';

const _line = Color(0xFF6F6C99);
const _lagnaFill = Color(0x298B5CF6);
const _houseNo = Color(0xFFCDBFFF);

const _abbrEn = {'Sun': 'Su', 'Moon': 'Mo', 'Mars': 'Ma', 'Mercury': 'Me', 'Jupiter': 'Ju', 'Venus': 'Ve', 'Saturn': 'Sa', 'Rahu': 'Ra', 'Ketu': 'Ke'};
const _abbrHi = {'Sun': 'सू', 'Moon': 'चं', 'Mars': 'मं', 'Mercury': 'बु', 'Jupiter': 'गु', 'Venus': 'शु', 'Saturn': 'श', 'Rahu': 'रा', 'Ketu': 'के'};

/// The short letters used for a planet in the diagrams and on the cards (Su, Mo, Ma ... or सू, चं, मं ...).
String planetAbbr(String key, String lang) => (lang == 'hi' ? _abbrHi : _abbrEn)[key] ?? key.substring(0, 2);

/// The charts that can be drawn: 'rashi' (the birth chart), 'moon' (the same signs with the Moon's sign as house 1),
/// 'navamsa' (D9), 'saptamsa' (D7, children) and 'dashamsa' (D10, career).
const chartKinds = ['rashi', 'moon', 'navamsa', 'saptamsa', 'dashamsa'];

/// The sign a planet is in, in the chosen chart.
int _signOf(KPlanet p, String chart) => switch (chart) {
      'navamsa' => p.navamsaSign,
      'saptamsa' => p.saptamsaSign,
      'dashamsa' => p.dashamsaSign,
      _ => p.sign.number, // the birth chart and the Moon chart use the birth signs
    };

/// The Lagna sign of the chosen chart (for the Moon chart, the Moon's sign).
int lagnaOf(Kundli k, String chart) => switch (chart) {
      'navamsa' => k.lagna.navamsaSign,
      'saptamsa' => k.lagna.saptamsaSign,
      'dashamsa' => k.lagna.dashamsaSign,
      'moon' => k.planet('Moon').sign.number,
      _ => k.lagna.sign.number,
    };

String _label(KPlanet p, String lang) => planetAbbr(p.key, lang) + (p.retrograde ? '(R)' : '');

/// The letters of the planets in each house (1..12). A retrograde planet gets "(R)". [chart] is 'rashi' or 'navamsa'.
Map<int, List<String>> labelsByHouse(Kundli k, String lang, [String chart = 'rashi']) {
  final lagna = lagnaOf(k, chart);
  final out = <int, List<String>>{};
  for (final p in k.planets) {
    out.putIfAbsent((_signOf(p, chart) - lagna + 12) % 12 + 1, () => []).add(_label(p, lang));
  }
  return out;
}

/// The letters of the planets in each sign (1..12), for the South Indian square.
Map<int, List<String>> labelsBySign(Kundli k, String lang, [String chart = 'rashi']) {
  final out = <int, List<String>>{};
  for (final p in k.planets) {
    out.putIfAbsent(_signOf(p, chart), () => []).add(_label(p, lang));
  }
  return out;
}

/// The sign that is in house [house] when [lagnaSign] rises (whole-sign houses).
int signInHouse(int lagnaSign, int house) => (lagnaSign + house - 2) % 12 + 1;

/// Where each sign sits in the South Indian square: (row, column), fixed. Pisces is top left, then clockwise.
const southCells = <int, (int, int)>{
  12: (0, 0), 1: (0, 1), 2: (0, 2), 3: (0, 3),
  4: (1, 3), 5: (2, 3),
  6: (3, 3), 7: (3, 2), 8: (3, 1), 9: (3, 0),
  10: (2, 0), 11: (1, 0),
};

/// The birth chart drawn as the North Indian diamond ('north') or the South Indian square ('south').
class ChartDiagram extends StatelessWidget {
  const ChartDiagram({super.key, required this.kundli, required this.lang, required this.style, required this.ascLabel, this.chart = 'rashi'});
  final Kundli kundli;
  final String chart; // one of chartKinds
  final String lang;
  final String style;
  final String ascLabel;

  @override
  Widget build(BuildContext context) {
    final lagna = lagnaOf(kundli, chart);
    return AspectRatio(
      aspectRatio: 1,
      child: CustomPaint(
        key: ValueKey('diagram-$style'),
        painter: style == 'south'
            ? _SouthPainter(lagna, labelsBySign(kundli, lang, chart), ascLabel)
            : _NorthPainter(lagna, labelsByHouse(kundli, lang, chart), ascLabel),
      ),
    );
  }
}

void _text(Canvas canvas, String t, Offset center, {double size = 13.5, FontWeight weight = FontWeight.w700, Color color = Night.text}) {
  final tp = TextPainter(
    text: TextSpan(text: t, style: TextStyle(fontSize: size, fontWeight: weight, color: color, fontFamily: 'Manrope', fontFamilyFallback: const ['NotoSansDevanagari'])),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
}

class _NorthPainter extends CustomPainter {
  _NorthPainter(this.lagna, this.byHouse, this.asc);
  final int lagna;
  final Map<int, List<String>> byHouse;
  final String asc;

  // Centres of the twelve houses and where their sign numbers go, on a 300 x 300 board. House 1 is the top diamond;
  // the others follow anticlockwise.
  static const centre = {1: Offset(150, 78), 2: Offset(75, 30), 3: Offset(32, 75), 4: Offset(75, 150), 5: Offset(32, 225), 6: Offset(75, 270), 7: Offset(150, 222), 8: Offset(225, 270), 9: Offset(268, 225), 10: Offset(225, 150), 11: Offset(268, 75), 12: Offset(225, 30)};
  static const signAt = {1: Offset(150, 130), 2: Offset(75, 62), 3: Offset(66, 75), 4: Offset(112, 150), 5: Offset(66, 225), 6: Offset(75, 238), 7: Offset(150, 172), 8: Offset(225, 238), 9: Offset(234, 225), 10: Offset(188, 150), 11: Offset(234, 75), 12: Offset(225, 62)};

  // Where each house's own number goes: the outer side of the house, away from its sign number.
  static const houseAt = {1: Offset(150, 24), 2: Offset(26, 13), 3: Offset(14, 40), 4: Offset(40, 150), 5: Offset(14, 260), 6: Offset(26, 287), 7: Offset(150, 274), 8: Offset(274, 287), 9: Offset(286, 260), 10: Offset(260, 150), 11: Offset(286, 40), 12: Offset(274, 13)};

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 300;
    canvas.scale(k);
    final stroke = Paint()..color = _line..style = PaintingStyle.stroke..strokeWidth = 1.3;
    canvas.drawPath(Path()..moveTo(150, 1)..lineTo(225, 75)..lineTo(150, 150)..lineTo(75, 75)..close(), Paint()..color = _lagnaFill);
    canvas.drawRect(const Rect.fromLTWH(1, 1, 298, 298), stroke);
    canvas.drawLine(const Offset(1, 1), const Offset(299, 299), stroke);
    canvas.drawLine(const Offset(299, 1), const Offset(1, 299), stroke);
    canvas.drawPath(Path()..moveTo(150, 1)..lineTo(299, 150)..lineTo(150, 299)..lineTo(1, 150)..close(), stroke);
    for (var h = 1; h <= 12; h++) {
      _text(canvas, '${signInHouse(lagna, h)}', signAt[h]!, size: 11, weight: FontWeight.w500, color: _line);
      _text(canvas, '$h', houseAt[h]!, size: 12, weight: FontWeight.w800, color: _houseNo);
      final planets = byHouse[h] ?? const [];
      for (var i = 0; i < planets.length; i++) {
        _text(canvas, planets[i], centre[h]! + Offset(0, (i - (planets.length - 1) / 2) * 16));
      }
    }
    _text(canvas, asc, const Offset(150, 52), size: 10, color: _houseNo);
  }

  @override
  bool shouldRepaint(covariant _NorthPainter old) => old.lagna != lagna || old.byHouse != byHouse || old.asc != asc;
}

class _SouthPainter extends CustomPainter {
  _SouthPainter(this.lagna, this.bySign, this.asc);
  final int lagna;
  final Map<int, List<String>> bySign;
  final String asc;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 300;
    canvas.scale(k);
    final stroke = Paint()..color = _line..style = PaintingStyle.stroke..strokeWidth = 1.3;
    for (final e in southCells.entries) {
      final (r, c) = e.value;
      final rect = Rect.fromLTWH(c * 75.0, r * 75.0, 75, 75);
      if (e.key == lagna) {
        canvas.drawRect(rect.deflate(1), Paint()..color = _lagnaFill);
        _text(canvas, asc, Offset(rect.right - 14, rect.top + 12), size: 9.5, weight: FontWeight.w800, color: _houseNo);
      }
      _text(canvas, '${(e.key - lagna + 12) % 12 + 1}', Offset(rect.left + 12, rect.top + 12), size: 12, weight: FontWeight.w800, color: _houseNo);
      final planets = bySign[e.key] ?? const [];
      // Two to a line when the letters are short (Su Mo); one to a line when a (R) makes them wide (Sa(R)).
      final perRow = planets.every((t) => t.length <= 2) ? 2 : 1;
      final rows = (planets.length + perRow - 1) ~/ perRow;
      for (var i = 0; i < planets.length; i++) {
        final inRow = planets.length - (i ~/ perRow) * perRow >= perRow ? perRow : planets.length - (i ~/ perRow) * perRow;
        final col = i % perRow;
        final row = i ~/ perRow;
        final x = rect.left + (inRow == 1 ? 37.5 : (col == 0 ? 22.0 : 54.0));
        _text(canvas, planets[i], Offset(x, rect.top + 44 + (row - (rows - 1) / 2) * 17));
      }
    }
    canvas.drawRect(const Rect.fromLTWH(1, 1, 298, 298), stroke);
    // Four full lines make the outer ring and the empty middle square; the other four are short, inside the ring only.
    for (final v in const [75.0, 225.0]) {
      canvas.drawLine(Offset(v, 1), Offset(v, 299), stroke);
      canvas.drawLine(Offset(1, v), Offset(299, v), stroke);
    }
    canvas.drawLine(const Offset(150, 1), const Offset(150, 75), stroke);
    canvas.drawLine(const Offset(150, 225), const Offset(150, 299), stroke);
    canvas.drawLine(const Offset(1, 150), const Offset(75, 150), stroke);
    canvas.drawLine(const Offset(225, 150), const Offset(299, 150), stroke);
  }

  @override
  bool shouldRepaint(covariant _SouthPainter old) => old.lagna != lagna || old.bySign != bySign || old.asc != asc;
}
