import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api/match.dart';
import '../../core/theme/tokens.dart';
import 'match_result_score.dart';

/// The entire data passed into the picture renderer.
class MatchShareCard {
  const MatchShareCard._(this.first, this.second, this.score, this.band);

  factory MatchShareCard.fromMatch(
    MatchResult match,
    String lang, {
    String? yourFirstName,
  }) {
    final accountName = yourFirstName?.trim() ?? '';
    String firstName(MatchPerson person) {
      final name = person.isYou && accountName.isNotEmpty
          ? accountName
          : person.label.trim();
      return name.split(RegExp(r'\s+', unicode: true)).first;
    }

    return MatchShareCard._(
      firstName(match.a),
      firstName(match.b),
      '${matchPoints(match.total)} / ${match.max}',
      match.bandText.of(lang),
    );
  }

  final String first;
  final String second;
  final String score;
  final String band;

  List<String> get lines => ['AstroDaily', '$first ♥ $second', score, band];

  Future<Uint8List> toPng() async {
    const size = Size(960, 640);
    final rect = Offset.zero & size;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..drawRect(rect, Paint()..color = Night.night950);
    final panel = rect.deflate(28);
    final outline = RRect.fromRectAndRadius(panel, const Radius.circular(52));
    canvas.drawRRect(outline, Paint()..color = Night.surface);
    canvas.drawRRect(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..shader = Night.glow.createShader(panel),
    );
    final [app, names, total, reading] = lines;
    _drawLine(canvas, app, size.width, 95, 34, Night.muted);
    _drawLine(canvas, names, size.width, 184, 53, Night.text);
    _drawLine(canvas, total, size.width, 310, 98, Night.text);
    _drawLine(canvas, reading, size.width, 467, 48, Night.text);
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      try {
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        if (png == null) throw StateError('Could not encode the match picture');
        return png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }

  void _drawLine(
    Canvas canvas,
    String text,
    double width,
    double y,
    double size,
    Color color,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: FontWeight.w700,
        ),
      ),
      maxLines: 2,
      ellipsis: '…',
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout(maxWidth: width - 144);
    painter.paint(canvas, Offset((width - painter.width) / 2, y));
    painter.dispose();
  }

  Future<void> share({required Rect origin}) async {
    final png = await toPng();
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(png, mimeType: 'image/png')],
        fileNameOverrides: const ['astrodaily-match.png'],
        sharePositionOrigin: origin,
      ),
    );
  }
}
