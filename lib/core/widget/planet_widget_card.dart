import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../api/planet_cards.dart';
import '../i18n/strings.dart';
import '../theme/planet_icon.dart';
import '../theme/tokens.dart';

/// One planet card as the "Planet card" widget shows it, already in the person's language.
@immutable
class PlanetWidgetCard {
  const PlanetWidgetCard({required this.area, required this.areaTitle, required this.planet, required this.headline, required this.placed, required this.message, required this.score});
  final String area; // career | money | relationships | health | mind (decides the colour)
  final String areaTitle; // CAREER
  final String planet; // Saturn
  final String headline;
  final String placed; // "Saturn · in Taurus · House 7"
  final String message;
  final String score; // "4 out of 5"

  @override
  bool operator ==(Object other) =>
      other is PlanetWidgetCard && other.area == area && other.areaTitle == areaTitle && other.planet == planet && other.headline == headline && other.placed == placed && other.message == message && other.score == score;

  @override
  int get hashCode => Object.hash(area, areaTitle, planet, headline, placed, message, score);
}

PlanetWidgetCard planetWidgetCard(PlanetCard c, String lang) {
  final s = Strings(lang);
  final area = c.areaName.of(lang);
  return PlanetWidgetCard(
    area: c.area,
    areaTitle: lang == 'hi' ? area : area.toUpperCase(),
    planet: c.planet,
    headline: c.headline,
    placed: '${c.planetName.of(lang)} · ${s.planetPlaced.replaceAll('{s}', c.sign.name.of(lang)).replaceAll('{h}', s.houseN.replaceAll('{n}', '${c.house}'))}',
    message: c.message,
    score: s.planetScore.replaceAll('{n}', '${c.score}'),
  );
}

/// The cards from the server's widget answer (what the background job gets with the widget token).
List<PlanetWidgetCard> planetWidgetCardsFromServer(Map<String, dynamic> j, String lang) =>
    [for (final c in j['cards'] as List) planetWidgetCard(PlanetCard.fromJson(c as Map<String, dynamic>), lang)];

/// Draws one planet card as a PNG (the Android widget shows these pictures, one after another). 380 x 200 logical
/// pixels, drawn at [scale] times that.
Future<Uint8List> renderPlanetWidgetCard(PlanetWidgetCard d, {double scale = 2.0}) async {
  const w = 380.0, h = 200.0;
  final color = Night.areaColor(d.area);
  final art = await loadPlanetArt(d.planet);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(scale);

  TextPainter text(String s, double size, FontWeight weight, Color c, {double maxWidth = 200, int maxLines = 1, double height = 1.2, String family = 'Manrope', FontStyle style = FontStyle.normal, double spacing = 0}) {
    return TextPainter(
      text: TextSpan(text: s, style: TextStyle(fontFamily: family, fontFamilyFallback: const ['NotoSansDevanagari'], fontSize: size, fontWeight: weight, fontStyle: style, color: c, height: height, letterSpacing: spacing)),
      textDirection: ui.TextDirection.ltr,
      maxLines: maxLines,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);
  }

  final card = RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, w, h), const Radius.circular(28));
  canvas.save();
  canvas.clipRRect(card);
  canvas.drawRect(const Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF07050C));
  canvas.drawRect(const Rect.fromLTWH(0, 0, w, h), Paint()..shader = ui.Gradient.radial(const Offset(84, 100), 190, [color.withValues(alpha: .34), Colors.transparent]));
  canvas.restore();
  canvas.drawRRect(card, Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = Colors.white.withValues(alpha: .10));

  // The planet, with a glow in the area's colour.
  const c = Offset(84, 100);
  canvas.drawCircle(c, 66, Paint()..shader = ui.Gradient.radial(c, 66, [color.withValues(alpha: .45), Colors.transparent]));
  canvas.save();
  canvas.translate(c.dx - 52, c.dy - 52);
  paintPlanet(canvas, const Size(104, 104), d.planet, art);
  canvas.restore();

  const x = 164.0, tw = 200.0;
  text(d.areaTitle, 10.5, FontWeight.w800, color, spacing: 2).paint(canvas, const Offset(x, 16));
  final head = text(d.headline, 17.5, FontWeight.w600, Night.text, maxWidth: tw, maxLines: 3, height: 1.2, family: 'serif');
  head.paint(canvas, const Offset(x, 34));
  final yPlaced = 34 + head.height + 6;
  text(d.placed, 10.5, FontWeight.w500, const Color(0xFFE9B7A6), maxWidth: tw, height: 1.2, family: 'serif', style: FontStyle.italic).paint(canvas, Offset(x, yPlaced));
  text(d.message, 11, FontWeight.w500, const Color(0xFFD9D5F5), maxWidth: tw, maxLines: 2, height: 1.35).paint(canvas, Offset(x, yPlaced + 17));
  text(d.score, 10.5, FontWeight.w800, color, maxWidth: tw).paint(canvas, const Offset(x, 178));

  final image = await recorder.endRecording().toImage((w * scale).round(), (h * scale).round());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  if (bytes == null) throw StateError('could not draw the planet widget picture');
  return bytes.buffer.asUint8List();
}
