import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/followups.dart';
import '../../core/state/dhruv_frequency.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../../core/toast.dart';

/// "How often Dhruv starts a chat": three choices, saved at once. Shown only when the server knows this setting.
class DhruvFrequencyRow extends ConsumerWidget {
  const DhruvFrequencyRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final setting = ref.watch(dhruvFrequencyProvider);
    if (setting == null) return const SizedBox.shrink();

    Future<void> choose(DhruvFrequency value) async {
      final toaster = ref.read(toasterProvider);
      try {
        await ref.read(dhruvFrequencyProvider.notifier).set(value);
      } catch (_) {
        toaster.error(s.dhruvOftenFailed, key: const ValueKey('dhruv-often-error'));
      }
    }

    Widget choice(DhruvFrequency value, String label) {
      final on = setting.value == value;
      return Semantics(
        button: true,
        selected: on,
        child: Material(
          color: on ? Night.text : Night.surfaceRaised,
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('dhruv-often-${value.name}'),
            onTap: setting.saving ? null : () => choose(value),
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
          const Icon(Icons.forum_outlined, size: 22, color: Night.text),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.dhruvOften, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                const SizedBox(height: 2),
                Text(s.dhruvOftenNote, style: const TextStyle(color: Night.muted, fontSize: 12.5, height: 1.4)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    choice(DhruvFrequency.daily, s.dhruvOftenDaily),
                    choice(DhruvFrequency.important, s.dhruvOftenImportant),
                    choice(DhruvFrequency.off, s.dhruvOftenOff),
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
