import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/auth.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';

/// Shown, and blocking, until a newly signed-in person agrees to how their data is used.
/// NOTE: this wording is a plain-language draft and must be reviewed by a lawyer before launch.
class ConsentScreen extends ConsumerWidget {
  const ConsentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final auth = ref.watch(authProvider);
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
              Text(s.consentTitle, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 26)),
              const SizedBox(height: 10),
              Text(s.consentIntro, style: const TextStyle(color: Night.muted, height: 1.5)),
              const SizedBox(height: 22),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(children: [point(s.consentPoint1), point(s.consentPoint2), point(s.consentPoint3), point(s.consentPoint4)]),
                ),
              ),
              if (!auth.busy && auth.problem == AuthProblem.failed)
                Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(s.consentFailed, key: const ValueKey('consent-error'), style: const TextStyle(color: Night.rose))),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('consent-accept'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Night.night950,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
                  ),
                  onPressed: auth.busy ? null : () => ref.read(authProvider.notifier).acceptConsent(),
                  child: auth.busy
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(s.accept, style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
              const SizedBox(height: 6),
              Center(
                child: TextButton(
                  key: const ValueKey('consent-decline'),
                  onPressed: auth.busy ? null : () => ref.read(authProvider.notifier).signOut(),
                  child: Text(s.decline, style: const TextStyle(color: Night.muted)),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
