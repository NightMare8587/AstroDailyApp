import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../auth/launch_screen.dart' show ZodiacRow;

/// A zodiac sign drawn as its glyph, in the app's glow colours.
class SignGlyph extends StatelessWidget {
  const SignGlyph(this.sign, this.size, {super.key});
  final int sign; // 1..12
  final double size;

  @override
  Widget build(BuildContext context) => ShaderMask(
        shaderCallback: (r) => Night.glow.createShader(r),
        child: Text(
          ZodiacRow.glyphs[sign - 1],
          style: TextStyle(fontFamily: 'ZodiacSymbols', fontSize: size, height: 1.4, color: Colors.white),
        ),
      );
}

/// The card at the top of a reading: a picture and a title, on the violet glow.
class FactHeader extends StatelessWidget {
  const FactHeader({super.key, required this.picture, required this.title});
  final Widget picture;
  final String title;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Night.line),
          gradient: const RadialGradient(colors: [Color(0x803A2B93), Color(0x1A140F3D)], radius: 0.9),
        ),
        child: Column(children: [
          picture,
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        ]),
      );
}

/// One fact as a tile: an icon, a small label and the value.
class FactTile extends StatelessWidget {
  const FactTile({super.key, required this.icon, required this.label, required this.value});
  final Widget icon;
  final String label, value;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
          decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: Night.line)),
          child: Column(children: [
            SizedBox(height: 48, child: Center(child: icon)),
            const SizedBox(height: 8),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: Night.muted)),
            const SizedBox(height: 2),
            Text(value, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
          ]),
        ),
      );
}

/// Small grey heading above a group, as on the love page.
class FactLabel extends StatelessWidget {
  const FactLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.4, color: Night.muted));
}
