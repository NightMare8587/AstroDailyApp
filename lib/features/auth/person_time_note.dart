import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';

/// Under the birth time: where to find it, and from My family a box to say it is not known.
class PersonTimeNote extends ConsumerWidget {
  const PersonTimeNote({super.key, required this.family, required this.unknown, required this.onChanged});
  final bool family, unknown;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final change = onChanged;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (family)
        CheckboxListTile(
          key: const ValueKey('person-no-time'),
          value: unknown,
          onChanged: change == null ? null : (v) => change(v ?? false),
          title: Text(s.familyNoTimeBox, style: const TextStyle(fontSize: 14)),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          dense: true,
          activeColor: Night.violet,
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
        child: Text(unknown ? s.familyNoTimeHint : s.timeBirthHint, style: const TextStyle(fontSize: 12.5, color: Night.muted, height: 1.35)),
      ),
    ]);
  }
}
