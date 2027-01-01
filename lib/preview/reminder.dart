import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/theme/starry_background.dart';
import '../core/theme/tokens.dart';
import 'words.dart';

/// PREVIEW ONLY. A drawing of the day 5 notification on a lock screen. The phone draws the real one, so its shape and
/// colours will differ; the icon, title and words are the ones to judge.
class PreviewReminder extends StatelessWidget {
  const PreviewReminder({super.key, required this.lang, this.onTap});
  final String lang;
  final VoidCallback? onTap;
  static const icon = 'android/app/src/main/res/drawable-xxhdpi/ic_notification.png'; // the app's own

  @override
  Widget build(BuildContext context) {
    final w = W(lang);
    return Scaffold(
      backgroundColor: Night.night950,
      body: StarryBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 56, 16, 24),
            child: Column(children: [
              const Text('10:00', style: TextStyle(fontSize: 76, fontWeight: FontWeight.w500, height: 1.1)),
              Text(DateFormat('EEEE, d MMMM', lang).format(remindOn), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              const SizedBox(height: 40),
              GestureDetector(
                key: const ValueKey('reminder'),
                onTap: onTap,
                child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Night.surfaceRaised, borderRadius: BorderRadius.circular(24)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(
                      width: 24,
                      height: 24,
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(color: Night.violet, shape: BoxShape.circle),
                      child: Image.asset(icon, color: Colors.white),
                    ),
                    const SizedBox(width: 10),
                    const Text('AstroDaily · now', style: TextStyle(fontSize: 13, color: Night.muted)),
                  ]),
                  const SizedBox(height: 10),
                  Text(w.noteTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.35)),
                  const SizedBox(height: 4),
                  Text(w.noteBody, style: const TextStyle(fontSize: 14.5, height: 1.45)),
                ]),
              )),
            ]),
          ),
        ),
      ),
    );
  }
}
