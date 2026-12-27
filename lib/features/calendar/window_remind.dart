import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/muhurta.dart';
import '../../core/reminders/local_reminders.dart';
import '../../core/state/providers.dart';
import '../today/today_style.dart';

/// "Remind me" for a time window: a notification 15 minutes before it opens (or when it opens, if that is sooner).
/// [id] is the reminder's own number, so setting it twice replaces it. Shows the time once it is set.
class WindowRemindButton extends ConsumerWidget {
  const WindowRemindButton({
    super.key,
    required this.window,
    required this.id,
    required this.title,
    required this.titleEn,
    required this.titleHi,
    this.label,
  });
  final MuhurtaWindow window;
  final int id;
  final String title;
  final String titleEn;
  final String titleHi;
  final String? label;

  String _hhmm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final setAt = ref.watch(reminderBookProvider)[id];
    final isSet = (setAt ?? 0) > DateTime.now().millisecondsSinceEpoch;

    Future<void> remind() async {
      var at = window.startAt.subtract(const Duration(minutes: 15));
      if (!at.isAfter(DateTime.now())) at = window.startAt;
      final ok = await ref
          .read(reminderBookProvider.notifier)
          .set(
            kind: 'timing_window',
            id: id,
            at: at,
            title: s.windowSoonTitle(title),
            titleEn: titleEn,
            titleHi: titleHi,
            body: window.range,
          );
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(s.reminderNeedsAllow)));
      }
    }

    return LightPillButton(
      done: isSet,
      label: isSet
          ? s.reminderSetAt(
              _hhmm(DateTime.fromMillisecondsSinceEpoch(setAt ?? 0)),
            )
          : label ?? s.remindBefore,
      onTap: isSet ? null : remind,
    );
  }
}
