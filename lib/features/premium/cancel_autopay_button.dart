import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/billing.dart';
import '../../core/state/providers.dart';
import '../../core/toast.dart';

/// Stops Razorpay auto-pay after asking once. Play subscriptions are cancelled in Google Play instead.
class CancelAutopayButton extends ConsumerStatefulWidget {
  const CancelAutopayButton({super.key});

  @override
  ConsumerState<CancelAutopayButton> createState() =>
      _CancelAutopayButtonState();
}

class _CancelAutopayButtonState extends ConsumerState<CancelAutopayButton> {
  bool _busy = false;

  Future<void> _cancel() async {
    final s = ref.read(settingsProvider).s;
    final toaster = ref.read(toasterProvider);
    final billing = ref.read(subscriptionProvider.notifier);
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.cancelAutopayTitle),
        content: Text(s.cancelAutopayBody),
        actions: [
          TextButton(
            key: const ValueKey('autopay-keep'),
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.keepAutopay),
          ),
          TextButton(
            key: const ValueKey('autopay-stop'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.cancelAutopay),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await billing.cancelAutopay();
      toaster.success(s.cancelAutopayDone);
    } catch (_) {
      toaster.error(s.cancelAutopayFailed);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => OutlinedButton(
    key: const ValueKey('cancel-autopay'),
    onPressed: _busy ? null : _cancel,
    child: Text(ref.watch(settingsProvider).s.cancelAutopay),
  );
}
