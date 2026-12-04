import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/inbox.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';

/// The bell: the messages sent to this account, newest first. Opening it marks them read; a tap on one goes where the
/// message pointed (the same screens a tapped notification opens).
class InboxPage extends ConsumerStatefulWidget {
  const InboxPage({super.key});
  @override
  ConsumerState<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends ConsumerState<InboxPage> {
  @override
  void initState() {
    super.initState();
    // Mark everything read once the list is on screen; the dots on the rows stay until the next visit.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        if ((ref.read(inboxProvider).value?.unread ?? 0) > 0) {
          await ref.read(apiClientProvider).markInboxRead();
        }
      } catch (_) {}
    });
  }

  String _when(DateTime at, String lang, String yesterday) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(at.year, at.month, at.day);
    final loc = lang == 'hi' ? 'hi' : 'en';
    try {
      if (day == today) return DateFormat.jm(loc).format(at);
      if (day == today.subtract(const Duration(days: 1))) return yesterday;
      return DateFormat('d MMM', loc).format(at);
    } catch (_) {
      return '${at.day}/${at.month}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final inbox = ref.watch(inboxProvider);

    Widget row(InboxItem m) => InkWell(
          key: ValueKey('inbox-${m.id}'),
          borderRadius: BorderRadius.circular(18),
          onTap: m.action == null
              ? null
              : () {
                  Navigator.of(context).pop();
                  ref.read(pendingActionProvider.notifier).set(m.action);
                },
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            decoration: BoxDecoration(
              color: Night.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: m.read ? Night.line : Night.cyan.withValues(alpha: .55)),
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.only(top: 5, right: 12),
                child: Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: m.read ? Colors.transparent : Night.cyan)),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(m.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
                    const SizedBox(width: 8),
                    Text(_when(m.at, settings.lang, s.yesterday), style: const TextStyle(fontSize: 12, color: Night.muted)),
                  ]),
                  const SizedBox(height: 4),
                  Text(m.body, style: const TextStyle(fontSize: 13.5, color: Night.muted, height: 1.4)),
                ]),
              ),
            ]),
          ),
        );

    return Scaffold(
      backgroundColor: Night.night950,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(s.notifications, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        child: inbox.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(child: Text(s.loadError, style: const TextStyle(color: Night.muted))),
          data: (b) => b.items.isEmpty
              ? Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(s.inboxEmpty, key: const ValueKey('inbox-empty'), textAlign: TextAlign.center, style: const TextStyle(color: Night.muted, height: 1.5))))
              : ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [for (final m in b.items) row(m)]),
        ),
      ),
    );
  }
}
