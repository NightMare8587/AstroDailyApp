import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/auth.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../me/me_screen.dart' show AccountActions;

/// The quiet way to sign out or delete the account on the screens a locked account can open: it has no Me tab.
class AccountButton extends ConsumerWidget {
  const AccountButton({super.key, this.overVideo = false, this.enabled = true});
  final bool overVideo; // looks like the clip's sound button
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButton(
        key: const ValueKey('locked-account'),
        tooltip: ref.watch(settingsProvider).s.account,
        onPressed: enabled ? () => _open(context) : null,
        icon: Icon(
          Icons.person_outline_rounded,
          size: 20,
          color: overVideo ? Colors.white70 : Night.muted,
          shadows: overVideo ? const [Shadow(blurRadius: 6)] : null,
        ),
      );

  void _open(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        showDragHandle: true,
        isScrollControlled: true, // as tall as its rows, also with large text
        backgroundColor: Night.surface,
        builder: (_) => const _AccountSheet(),
      );
}

class _AccountSheet extends ConsumerWidget {
  const _AccountSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          key: const ValueKey('account-sheet'),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
              child: Text(
                ref.watch(authProvider).user?.email ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: Night.muted),
              ),
            ),
            const AccountActions(), // the Me tab's own rows, with their questions
          ]),
        ),
      );
}
