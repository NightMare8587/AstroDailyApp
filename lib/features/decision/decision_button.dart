import 'package:flutter/material.dart';

import '../premium/premium_button.dart';

/// The one big button at the bottom of the decision screens.
class DecisionButton extends StatelessWidget {
  const DecisionButton({super.key, required this.label, required this.onTap, this.busy = false});
  final String label;
  final VoidCallback? onTap; // null: greyed out
  final bool busy;

  @override
  Widget build(BuildContext context) => PremiumButton(label: label, onTap: onTap, busy: busy);
}
