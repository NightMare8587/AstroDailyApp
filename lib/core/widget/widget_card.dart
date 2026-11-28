import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../api/models.dart';
import '../i18n/strings.dart';
import '../theme/tokens.dart';

/// Everything the home-screen widget shows, already in the person's language.
@immutable
class WidgetCardData {
  const WidgetCardData({required this.isoDate, required this.weekday, required this.dateText, required this.sign, required this.score, required this.outOf, required this.line, required this.goodLabel, required this.goodRange, required this.lang});
  final String isoDate; // yyyy-MM-dd, the day the card is for
  final String weekday; // Saturday
  final String dateText; // 28 Nov
  final String sign; // the person's Moon sign
  final int score; // 1..5
  final String outOf; // "out of 5"
  final String line; // a sentence or two for the day
  final String goodLabel; // "Good time"
  final String? goodRange; // "14:46–16:05"
  final String lang;

  @override
  bool operator ==(Object other) =>
      other is WidgetCardData && other.isoDate == isoDate && other.weekday == weekday && other.dateText == dateText && other.sign == sign && other.score == score && other.line == line && other.goodRange == goodRange && other.lang == lang;

  @override
  int get hashCode => Object.hash(isoDate, weekday, dateText, sign, score, line, goodRange, lang);
}

String _fmt(String pattern, DateTime d, String lang) {
  try {
    return DateFormat(pattern, lang == 'hi' ? 'hi' : 'en').format(d);
  } catch (_) {
    return '${d.day}/${d.month}'; // locale data missing: a plain date rather than nothing
  }
}

/// The widget's content from today's card and, when it has arrived, the written paragraph.
WidgetCardData buildWidgetCardData({required DayCard card, required String? paragraph, required String lang}) {
  final s = Strings(lang);
  final d = DateTime.tryParse(card.date) ?? DateTime.now();
  final fallback = card.dos.isEmpty ? '' : card.dos.first.display;
  return WidgetCardData(
    isoDate: card.date,
    weekday: _fmt('EEEE', d, lang),
    dateText: _fmt('d MMM', d, lang),
    sign: card.rashiName?.of(lang) ?? '',
    score: card.score,
    outOf: s.outOf5,
    line: (paragraph != null && paragraph.trim().isNotEmpty ? paragraph.trim() : fallback),
    goodLabel: s.goodTime,
    goodRange: card.best.isEmpty ? null : card.best.first.range,
    lang: lang,
  );
}

/// Draws the day card as a PNG (the Android widget shows this picture). Size is 380 x 200 logical pixels, drawn at
/// [scale] times that.
Future<Uint8List> renderWidgetCard(WidgetCardData d, {double scale = 2.5}) async {
  const w = 380.0, h = 200.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(scale);
  const family = 'Manrope';
  const fallback = ['NotoSansDevanagari'];

  TextPainter text(String s, double size, FontWeight weight, Color color, {double maxWidth = w, int maxLines = 1, double height = 1.2}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: TextStyle(fontFamily: family, fontFamilyFallback: fallback, fontSize: size, fontWeight: weight, color: color, height: height)),
      textDirection: ui.TextDirection.ltr,
      maxLines: maxLines,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);
    return tp;
  }

  // Card background with a soft violet glow, like the app's sky.
  final card = RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, w, h), const Radius.circular(28));
  canvas.save();
  canvas.clipRRect(card);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, w, h),
    Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Night.indigo, Night.dusk]).createShader(const Rect.fromLTWH(0, 0, w, h)),
  );
  canvas.drawCircle(const Offset(w - 40, 20), 110, Paint()..shader = ui.Gradient.radial(const Offset(w - 40, 20), 110, [Night.violet.withValues(alpha: .35), Colors.transparent]));
  canvas.restore();
  canvas.drawRRect(card, Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = Colors.white.withValues(alpha: .10));

  // Top left: the weekday, the date, the Moon sign.
  text(d.weekday, 12, FontWeight.w600, Night.muted).paint(canvas, const Offset(20, 16));
  text(d.dateText, 28, FontWeight.w800, Night.text, height: 1.15).paint(canvas, const Offset(20, 32));
  if (d.sign.isNotEmpty) text(d.sign, 13, FontWeight.w700, const Color(0xFFB9ADFF), maxWidth: 220).paint(canvas, const Offset(20, 68));

  // Top right: the score ring, drawn like the one in the app.
  const ringC = Offset(w - 50, 52);
  const ringR = 31.0;
  canvas.drawCircle(ringC, ringR, Paint()..style = PaintingStyle.stroke..strokeWidth = 6..color = Colors.white.withValues(alpha: .10));
  final arc = Rect.fromCircle(center: ringC, radius: ringR);
  canvas.drawArc(
    arc,
    -math.pi / 2,
    2 * math.pi * (d.score.clamp(0, 5) / 5),
    false,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(startAngle: -math.pi / 2, endAngle: 3 * math.pi / 2, colors: [Night.cyan, Color(0xFF7B5CFF), Night.pink]).createShader(arc),
  );
  final num = text('${d.score}', 24, FontWeight.w800, Night.text, height: 1.0);
  num.paint(canvas, Offset(ringC.dx - num.width / 2, ringC.dy - num.height / 2 - 3));
  final of = text(d.outOf.toUpperCase(), 7.5, FontWeight.w700, Night.muted, maxWidth: 52, height: 1.0);
  of.paint(canvas, Offset(ringC.dx - of.width / 2, ringC.dy + 11));

  // Bottom: a lighter card with a line from today's horoscope and the good time.
  final lower = RRect.fromRectAndRadius(const Rect.fromLTWH(12, 98, w - 24, 90), const Radius.circular(20));
  canvas.drawRRect(lower, Paint()..color = Night.surface.withValues(alpha: .92));
  canvas.drawRRect(lower, Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = Colors.white.withValues(alpha: .08));
  if (d.line.isNotEmpty) text(d.line, 12.5, FontWeight.w500, const Color(0xFFD9D5F5), maxWidth: w - 24 - 28, maxLines: 2, height: 1.4).paint(canvas, const Offset(26, 108));
  if (d.goodRange != null) {
    final label = text('${d.goodLabel}  ', 11.5, FontWeight.w600, Night.muted, maxWidth: 140, height: 1.0);
    final range = text(d.goodRange!, 12.5, FontWeight.w800, Night.teal, maxWidth: 160, height: 1.0);
    const y = 167.0;
    final pill = RRect.fromRectAndRadius(Rect.fromLTWH(20, y - 6, label.width + range.width + 20, 22), const Radius.circular(99));
    canvas.drawRRect(pill, Paint()..color = Night.teal.withValues(alpha: .14));
    label.paint(canvas, Offset(30, y));
    range.paint(canvas, Offset(30 + label.width, y - .5));
  }

  final image = await recorder.endRecording().toImage((w * scale).round(), (h * scale).round());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  if (bytes == null) throw StateError('could not draw the widget picture');
  return bytes.buffer.asUint8List();
}

/// Hands the finished card to the phone's home-screen widget. Null on platforms without one.
abstract class WidgetBridge {
  Future<void> update(WidgetCardData data);
}

class AndroidWidgetBridge implements WidgetBridge {
  static const _channel = MethodChannel('astrodaily/widget');

  @override
  Future<void> update(WidgetCardData data) async {
    try {
      final png = await renderWidgetCard(data);
      await _channel.invokeMethod<void>('update', {'png': png, 'date': data.isoDate});
    } on MissingPluginException {
      // not running on a phone that has the widget: nothing to update
    } on PlatformException catch (e) {
      debugPrint('widget update failed: ${e.code}');
    }
  }
}
