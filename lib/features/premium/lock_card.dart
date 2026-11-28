import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import 'paywall_page.dart';

/// A part of the app that is for paying users: says so and opens the Premium page.
class LockCard extends StatelessWidget {
  const LockCard({super.key, required this.title, required this.line});
  final String title;
  final String line;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Night.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: Night.gold.withValues(alpha: .35))),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PaywallPage())),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            const Icon(Icons.lock_outline_rounded, color: Night.gold, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(line, style: const TextStyle(color: Night.gold, fontSize: 13, fontWeight: FontWeight.w600)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: Night.muted),
          ]),
        ),
      ),
    );
  }
}
