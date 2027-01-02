import 'package:flutter/material.dart';

import 'paywall_page.dart';
import 'premium_button.dart';

class PremiumUnlockButton extends StatelessWidget {
  const PremiumUnlockButton({
    super.key,
    required this.label,
    required this.source,
  });

  final String label;
  final String source;

  @override
  Widget build(BuildContext context) => PremiumButton(
    label: label,
    onTap: () => PaywallPage.openLocked(context, source),
  );
}
