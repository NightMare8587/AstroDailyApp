import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/billing.dart' show isPremiumProvider;
import '../../core/theme/tokens.dart';
import '../premium/paywall_page.dart';

/// True for a signed-in account that is known not to be Premium (while it is still loading nothing is locked).
bool isFreeAccount(WidgetRef ref) => ref.watch(isPremiumProvider) == false;

/// A reading that is for paying users: the first lines fade out, with a gold line that opens Premium.
class PeekLock extends StatelessWidget {
  const PeekLock({
    super.key,
    required this.text,
    required this.cta,
    required this.feature,
    this.subject,
  });
  final String text;
  final String cta;
  final String feature;
  final String? subject;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () =>
          PaywallPage.openLocked(context, feature, subject: subject),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Colors.transparent], stops: [0.25, 1]).createShader(r),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 62),
            child: ClipRect(child: Text(text, style: const TextStyle(fontSize: 14, height: 1.55, color: Night.muted))),
          ),
        ),
        const SizedBox(height: 10),
        Row(children: [
          const Icon(Icons.lock_outline_rounded, color: Night.gold, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(cta, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Night.gold))),
          const Icon(Icons.chevron_right_rounded, color: Night.muted),
        ]),
      ]),
    );
  }
}
