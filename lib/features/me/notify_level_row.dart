import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/notify_plan.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../../core/toast.dart';

/// All, Fewer or Off for the daily notification plan, saved at once. Shown only while the server's plan is on.
class NotifyLevelRow extends ConsumerWidget {
  const NotifyLevelRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final plan = ref.watch(notifyPlanProvider);
    if (plan == null || !plan.on) return const SizedBox.shrink();

    Future<void> choose(String level) async {
      final toaster = ref.read(toasterProvider);
      try {
        await ref.read(notifyPlanProvider.notifier).setLevel(level);
      } catch (_) {
        toaster.error(s.dhruvOftenFailed, key: const ValueKey('notify-level-error'));
      }
    }

    Widget choice(String level, String label) {
      final on = plan.level == level;
      return Semantics(
        button: true,
        selected: on,
        child: Material(
          color: on ? Night.text : Night.surfaceRaised,
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('notify-level-$level'),
            onTap: plan.saving ? null : () => choose(level),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: on ? Night.night950 : Night.muted)),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.notifications_none_rounded, size: 22, color: Night.text),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.notifyLevel, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    choice('all', s.notifyAll),
                    choice('fewer', s.notifyFewer),
                    choice('off', s.notifyOff),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
