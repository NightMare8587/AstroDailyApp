import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';

/// Nobody saved yet.
class FamilyEmpty extends ConsumerWidget {
  const FamilyEmpty({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
        child: Column(key: const ValueKey('family-empty'), mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 88,
            height: 88,
            decoration: const BoxDecoration(gradient: Night.glow, shape: BoxShape.circle),
            child: const Icon(Icons.group_outlined, size: 42, color: Night.night950),
          ),
          const SizedBox(height: 20),
          Text(s.familyEmptyTitle, textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(s.familyEmptyBody, textAlign: TextAlign.center, style: const TextStyle(color: Night.muted, height: 1.5)),
        ]),
      ),
    );
  }
}

class FamilyLoadFailed extends ConsumerWidget {
  const FamilyLoadFailed({super.key, required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(s.familyLoadFailed, key: const ValueKey('family-failed'), textAlign: TextAlign.center, style: const TextStyle(color: Night.muted, height: 1.5)),
          const SizedBox(height: 12),
          TextButton(key: const ValueKey('family-retry'), onPressed: onRetry, child: Text(s.retry)),
        ]),
      ),
    );
  }
}

/// The glowing button pinned at the bottom, as on the Compatibility page.
class FamilyAddButton extends StatelessWidget {
  const FamilyAddButton({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(99),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(gradient: Night.glowDeep, borderRadius: BorderRadius.circular(99)),
            child: InkWell(
              key: const ValueKey('family-add'),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.add_rounded, color: Colors.white, size: 20),
                  const SizedBox(width: 6),
                  Flexible(child: Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: Colors.white))),
                ]),
              ),
            ),
          ),
        ),
      );
}
