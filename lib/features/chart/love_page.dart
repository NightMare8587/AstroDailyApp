import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';

/// The written love and partnership reading, built from the person's own chart by the server.
class LovePage extends ConsumerWidget {
  const LovePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final reading = ref.watch(loveReadingProvider);
    return Scaffold(
      backgroundColor: Night.night950,
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, title: Text(s.loveTitle)),
      body: StarryBackground(
        child: SafeArea(
          child: reading.when(
            loading: () => Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const CircularProgressIndicator(key: ValueKey('love-loading')),
                const SizedBox(height: 16),
                Text(s.loveWriting, style: const TextStyle(color: Night.muted)),
              ]),
            ),
            error: (_, _) => Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(s.loveFailed, key: const ValueKey('love-failed'), style: const TextStyle(color: Night.muted)),
                const SizedBox(height: 12),
                TextButton(key: const ValueKey('love-retry'), onPressed: () => ref.invalidate(loveReadingProvider), child: Text(s.tryAgain)),
              ]),
            ),
            data: (text) => ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
              Container(
                key: const ValueKey('love-text'),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: Night.line)),
                child: Text(text, style: const TextStyle(fontSize: 15, height: 1.6, color: Night.text)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
