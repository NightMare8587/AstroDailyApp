import 'package:flutter/material.dart';

/// A small terms line: both sentences on one line when they fit, otherwise
/// the renewal sentence and the cancellation sentence on separate lines.
class TermsLine extends StatelessWidget {
  const TermsLine(
    this.text, {
    super.key,
    required this.style,
    this.textAlign = TextAlign.start,
  });

  final String text;
  final TextStyle style;
  final TextAlign textAlign;

  static (String, String)? _sentences(String text) {
    final dot = text.indexOf('. ');
    final danda = text.indexOf('। ');
    int at = -1;
    if (dot >= 0 && (danda < 0 || dot < danda)) {
      at = dot;
    } else if (danda >= 0) {
      at = danda;
    }
    if (at < 0) return null;
    final first = text.substring(0, at + 1).trim();
    final second = text.substring(at + 2).trim();
    if (first.isEmpty || second.isEmpty) return null;
    return (first, second);
  }

  @override
  Widget build(BuildContext context) {
    final parts = _sentences(text);
    if (parts == null) return Text(text, textAlign: textAlign, style: style);
    return Wrap(
      alignment: textAlign == TextAlign.center
          ? WrapAlignment.center
          : WrapAlignment.start,
      spacing: 4,
      runSpacing: 0,
      children: [
        Text(parts.$1, textAlign: textAlign, style: style),
        Text(parts.$2, textAlign: textAlign, style: style),
      ],
    );
  }
}
