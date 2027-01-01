import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../legal/legal_web_page.dart';

/// "Before we begin": what we keep and why, in plain words. Opened from the ? on the setup page. It is information only:
/// a link opens the Privacy Policy, and the button closes the page.
/// NOTE: this wording is a plain-language draft and must be reviewed by a lawyer before launch.
class DataUsePage extends ConsumerWidget {
  const DataUsePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    Widget point(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(padding: EdgeInsets.only(top: 6), child: Icon(Icons.circle, size: 6, color: Night.violet)),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: const TextStyle(height: 1.55, fontSize: 14.5))),
          ]),
        );
    return Scaffold(
      backgroundColor: Night.night950,
      body: StarryBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 28, 22, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.consentTitle, key: const ValueKey('data-use-title'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 26)),
              const SizedBox(height: 10),
              Text(s.consentIntro, style: const TextStyle(color: Night.muted, height: 1.5)),
              const SizedBox(height: 22),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(children: [point(s.consentPoint1), point(s.consentPoint2), point(s.consentPoint3), point(s.consentPoint4)]),
                ),
              ),
              Center(
                child: TextButton(
                  key: const ValueKey('data-use-privacy'),
                  onPressed: () {
                    final build = ref.read(legalPageBuilderProvider);
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => build(s.legalPrivacy, AppConfig.privacyUrl)));
                  },
                  child: Text(s.legalPrivacy, style: const TextStyle(color: Night.violet, decoration: TextDecoration.underline)),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('data-use-ok'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Night.night950,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(s.understood, style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
