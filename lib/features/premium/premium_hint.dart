import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import 'paywall_page.dart';

/// A single small invitation after the free content.
class PremiumHint extends StatelessWidget {
  const PremiumHint({super.key, required this.label, required this.source});
  final String label;
  final String source;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: TextButton(
      style: TextButton.styleFrom(
        foregroundColor: Night.muted,
        alignment: AlignmentDirectional.centerStart,
      ),
      onPressed: () => PaywallPage.openLocked(context, source),
      child: Text(label),
    ),
  );
}
