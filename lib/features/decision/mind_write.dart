import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';
import '../today/today_style.dart';

/// "Something else": their own words, with a few ideas for when none come.
class MindWrite extends StatelessWidget {
  const MindWrite({super.key, required this.s, required this.controller, required this.enabled});
  final Strings s;
  final TextEditingController controller;
  final bool enabled;

  /// Letters as a person counts them, and the most the server takes in code points (a Hindi letter can be several).
  static const maxLetters = 200;
  static const maxCodePoints = 600;

  /// Keeps whole letters while they fit the server, so what is on screen is exactly what is sent.
  static final fitsServer = TextInputFormatter.withFunction((before, after) {
    if (after.text.runes.length <= maxCodePoints) return after;
    var used = 0;
    final kept = after.text.characters.takeWhile((c) => (used += c.runes.length) <= maxCodePoints).join();
    return TextEditingValue(text: kept, selection: TextSelection.collapsed(offset: kept.length));
  });

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: c, width: 1.5));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(s.decOtherTitle, style: const TextStyle(fontSize: 22, height: 1.3, fontWeight: FontWeight.w800, color: Night.text)),
      const SizedBox(height: Gap.m),
      TextField(
        key: const ValueKey('mind-text'),
        controller: controller,
        enabled: enabled,
        minLines: 3,
        maxLines: 6,
        maxLength: maxLetters,
        inputFormatters: [fitsServer],
        textCapitalization: TextCapitalization.sentences,
        style: const TextStyle(fontSize: 16, height: 1.45, color: Night.text),
        decoration: InputDecoration(
          hintText: s.decOtherHint,
          hintMaxLines: 4,
          hintStyle: const TextStyle(color: Night.muted),
          counterText: '',
          filled: true,
          fillColor: Night.surfaceRaised,
          enabledBorder: border(Night.violet),
          focusedBorder: border(Night.violet),
          disabledBorder: border(Night.line),
        ),
      ),
      const SizedBox(height: 6),
      Text(s.decOtherNote, style: const TextStyle(fontSize: 12, color: Night.muted)),
      const SizedBox(height: Gap.l),
      Text(s.decOtherIdeas, style: const TextStyle(fontSize: 13, color: Night.muted)),
      const SizedBox(height: Gap.s),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (i, idea) in [s.decIdeaAbroad, s.decIdeaHome, s.decIdeaChart].indexed)
          Material(
            color: Colors.transparent,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: Night.line)),
            child: InkWell(
              key: ValueKey('mind-idea-$i'),
              borderRadius: BorderRadius.circular(22),
              onTap: enabled ? () => controller.value = TextEditingValue(text: idea, selection: TextSelection.collapsed(offset: idea.length)) : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                child: Text(idea, style: const TextStyle(fontSize: 13, color: Night.text)),
              ),
            ),
          ),
      ]),
    ]);
  }
}

/// Their words, then what Dhruv understood.
class MindConfirm extends StatelessWidget {
  const MindConfirm({super.key, required this.asked, required this.line});
  final String asked;
  final String line;

  @override
  Widget build(BuildContext context) {
    const words = TextStyle(fontSize: 15.5, height: 1.5, color: Night.text);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(left: 32),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: BoxDecoration(gradient: Night.glowDeep, borderRadius: BorderRadius.circular(20)),
          child: Text(asked, style: words.copyWith(color: Colors.white)),
        ),
      ),
      const SizedBox(height: Gap.m),
      Align(
        alignment: Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(right: 24),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: BoxDecoration(color: Night.surfaceRaised, borderRadius: BorderRadius.circular(20)),
          child: Text(line, key: const ValueKey('mind-line'), style: words),
        ),
      ),
    ]);
  }
}
