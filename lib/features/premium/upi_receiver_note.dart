import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';

/// Says whose name the UPI app will show, so it does not come as a surprise. Goes directly above the pay button, and
/// shows only when Razorpay takes the money. Remove it together with [AppConfig.upiReceiver].
class UpiReceiverNote extends ConsumerWidget {
  const UpiReceiverNote({super.key, required this.provider});
  final String? provider; // of the plans on sale

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (provider != 'razorpay') return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        ref.watch(settingsProvider).s.upiReceiver(AppConfig.upiReceiver),
        key: const ValueKey('upi-receiver'),
        // Grows less with the phone's text size, like the button under it, so it does not push that off the screen.
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 11.5, height: 1.3, color: Night.muted),
      ),
    );
  }
}
