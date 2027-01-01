import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../preview/flags.dart';

/// The one big button at the bottom of the decision screens.
class DecisionButton extends StatelessWidget {
  const DecisionButton({super.key, required this.label, required this.onTap, this.busy = false});
  final String label;
  final VoidCallback? onTap; // null: greyed out
  final bool busy;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onTap == null && !busy ? .45 : 1,
        child: Material(
          color: Colors.transparent,
          child: Ink(
            // Preview: the paywall's flat colour, so every main button looks the same.
            decoration: BoxDecoration(
                gradient: previewBuild26 ? null : Night.glowDeep,
                color: previewBuild26 ? const Color(0xFF6446E6) : null,
                borderRadius: BorderRadius.circular(99)),
            child: InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: busy ? null : onTap,
              child: Container(
                constraints: const BoxConstraints(minHeight: 54),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: busy
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                    : Text(
                        label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
              ),
            ),
          ),
        ),
      );
}
