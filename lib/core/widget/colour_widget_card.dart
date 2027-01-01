import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../api/daily_cards.dart';
import '../api/day_window.dart';
import '../i18n/strings.dart';
import '../theme/daily_style.dart';
import '../theme/tokens.dart';

/// What the "Colour and more" widget shows on one date from one time of it, already in the person's language.
@immutable
class ColourWidgetData {
  const ColourWidgetData({required this.isoDate, required this.from, required this.dateText, required this.headline, required this.swatch, required this.cells});
  final String isoDate;
  final String from; // HHmm: shown from then until the date's next picture (the good time moves on when one ends)
  String get name => '${isoDate}_$from'; // the picture's file name carries both
  final String dateText; // Thursday, 31 Dec
  final String headline; // Wear yellow
  final String? swatch;
  final List<({String kind, String label, String value})> cells; // only the cards that day has
}

/// The widget's days. A day without a colour card has nothing to head the widget with, so it is left to the note.
List<ColourWidgetData> colourWidgetDays(List<DailyDay> days, String lang) {
  final s = Strings(lang);
  final labels = {'good_time': s.goodTime, 'food': s.widgetSkip, 'travel': s.widgetTravel, 'hair': s.widgetHair};
  String dateText(String iso) {
    final d = DateTime.parse(iso);
    try {
      return DateFormat('EEEE, d MMM', lang == 'hi' ? 'hi' : 'en').format(d);
    } catch (_) {
      return '${d.day}/${d.month}'; // locale data missing: a plain date rather than nothing
    }
  }

  ColourWidgetData picture(String iso, DateTime at, DailyCard colour, List<DailyCard> cards) => ColourWidgetData(
        isoDate: iso,
        from: slotName(at),
        dateText: dateText(iso),
        headline: colour.title.of(lang),
        swatch: colour.swatch,
        cells: [
          for (final c in cards)
            if (labels[c.kind] case final label?) (kind: c.kind, label: label, value: c.value.of(lang)),
        ],
      );

  return [
    for (final day in days)
      for (final colour in day.cards.where((c) => c.kind == 'colour').take(1))
        // One picture from midnight, and one from the end of each good time: what "Best time today" shows then.
        for (final at in changeMoments([for (final c in day.cards) if (c.window != null) c.window!], DateTime.parse(day.date)))
          picture(day.date, at, colour, cardsAt(day.cards, DateTime.parse(day.date), at)),
  ];
}

/// Draws one day as a PNG (the Android widget shows this picture). Size is 380 x 200 logical pixels, drawn at [scale]
/// times that.
Future<Uint8List> renderColourWidgetCard(ColourWidgetData d, {double scale = 2.5}) async {
  const w = 380.0, h = 200.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(scale);

  TextPainter text(String s, double size, FontWeight weight, Color color, {double maxWidth = w, String family = 'Manrope'}) => TextPainter(
        text: TextSpan(text: s, style: TextStyle(fontFamily: family, fontFamilyFallback: const ['NotoSansDevanagari'], fontSize: size, fontWeight: weight, color: color, height: 1.25)),
        textDirection: ui.TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: maxWidth);

  // As large as asked, smaller when the words are long, cut only as a last resort.
  TextPainter fitted(String s, double size, FontWeight weight, Color color, double maxWidth) {
    var at = size;
    var tp = text(s, at, weight, color, maxWidth: maxWidth);
    while (tp.didExceedMaxLines && at > size * .75) {
      at -= .5;
      tp = text(s, at, weight, color, maxWidth: maxWidth);
    }
    return tp;
  }

  const bounds = Rect.fromLTWH(0, 0, w, h);
  final card = RRect.fromRectAndRadius(bounds, const Radius.circular(28));
  canvas.drawRRect(card, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Night.indigo, Night.dusk]).createShader(bounds));
  canvas.drawRRect(card, Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = Night.line);

  final swatch = RRect.fromRectAndRadius(const Rect.fromLTWH(19, 16, 58, 58), const Radius.circular(17));
  canvas.drawRRect(swatch, Paint()..color = wearColours[d.swatch] ?? Night.surfaceRaised);
  canvas.drawRRect(swatch, Paint()..style = PaintingStyle.stroke..strokeWidth = d.swatch == 'white' ? 1.5 : 1..color = d.swatch == 'white' ? const Color(0xFF6B6890) : swatchEdge);
  text(d.dateText, 12, FontWeight.w600, Night.muted, maxWidth: 270).paint(canvas, const Offset(91, 22));
  fitted(d.headline, 25, FontWeight.w800, Night.text, 270).paint(canvas, const Offset(91, 39));

  if (d.cells.isNotEmpty) {
    const panel = Rect.fromLTWH(19, 86, w - 38, 100);
    canvas.drawRRect(RRect.fromRectAndRadius(panel, const Radius.circular(18)), Paint()..color = const Color(0xFF191630));
    final rows = (d.cells.length + 1) ~/ 2;
    final rowHeight = rows == 1 ? panel.height : panel.height / 2;
    final half = (panel.width - 26) / 2;
    for (final (i, cell) in d.cells.indexed) {
      final x = panel.left + 13 + (i % 2) * half;
      final middle = panel.top + rowHeight * (i ~/ 2) + rowHeight / 2;
      final look = dailyIcons[cell.kind]!;
      final icon = text(String.fromCharCode(look.$1.codePoint), 20, FontWeight.w400, look.$2, family: look.$1.fontFamily!);
      icon.paint(canvas, Offset(x, middle - icon.height / 2));
      final label = fitted(cell.label, 11.5, FontWeight.w500, Night.muted, half - 33);
      final value = fitted(cell.value, 14.5, FontWeight.w700, Night.text, half - 33);
      final top = middle - (label.height + value.height) / 2;
      label.paint(canvas, Offset(x + 29, top));
      value.paint(canvas, Offset(x + 29, top + label.height));
    }
  }

  final image = await recorder.endRecording().toImage((w * scale).round(), (h * scale).round());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  if (bytes == null) throw StateError('could not draw the colour widget picture');
  return bytes.buffer.asUint8List();
}
