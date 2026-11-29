import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/auth.dart';
import '../../core/state/providers.dart';
import '../../core/toast.dart';
import '../../core/theme/tokens.dart';

/// The sign-in card (signed out) or the account row with sign out and delete (signed in). Lives on the Me tab.
class AccountSection extends ConsumerWidget {
  const AccountSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final s = ref.watch(settingsProvider).s;
    final card = BoxDecoration(
      color: Night.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Night.line),
    );

    if (auth.status == AuthStatus.loading) {
      return Container(
        height: 96,
        decoration: card,
        child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }

    if (!auth.signedIn) {
      final problem = switch (auth.problem) {
        AuthProblem.network => s.signInNetwork,
        AuthProblem.failed => s.signInFailed,
        AuthProblem.none => null,
      };
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.signInTitle, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 17)),
            const SizedBox(height: 6),
            Text(s.signInBody, style: const TextStyle(color: Night.muted, height: 1.5, fontSize: 13.5)),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const ValueKey('sign-in'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Night.night950,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
                ),
                onPressed: auth.busy ? null : () => ref.read(authProvider.notifier).signIn(),
                child: auth.busy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'G',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: Night.blue),
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              s.continueGoogle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            if (problem != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  problem,
                  key: const ValueKey('sign-in-problem'),
                  style: const TextStyle(color: Night.rose, fontSize: 12.5),
                ),
              ),
          ],
        ),
      );
    }

    final user = auth.user!;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: const BoxDecoration(gradient: Night.glow, shape: BoxShape.circle),
                child: Text(
                  user.displayName.characters.first.toUpperCase(),
                  style: const TextStyle(color: Night.night950, fontWeight: FontWeight.w800, fontSize: 18),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.displayName,
                      key: const ValueKey('account-name'),
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      user.email,
                      style: const TextStyle(color: Night.muted, fontSize: 12.5),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Asks, then deletes the account. Used by the Delete row on the Me tab.
Future<void> confirmDeleteAccount(BuildContext context, WidgetRef ref) async {
  final s = ref.read(settingsProvider).s;
  final sure = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Night.surface,
      title: Text(s.deleteTitle),
      content: Text(s.deleteBody, style: const TextStyle(height: 1.5)),
      actions: [
        TextButton(key: const ValueKey('delete-cancel'), onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
        TextButton(
          key: const ValueKey('delete-confirm'),
          style: TextButton.styleFrom(foregroundColor: Night.rose),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(s.deleteConfirm),
        ),
      ],
    ),
  );
  if (sure != true) return;
  final toaster = ref.read(toasterProvider); // the screen is gone once the account is
  final ok = await ref.read(authProvider.notifier).deleteAccount();
  if (ok) {
    toaster.success(s.accountDeleted);
  } else {
    toaster.error(s.deleteFailed);
  }
}

/// Asks, then signs out.
Future<void> confirmSignOut(BuildContext context, WidgetRef ref) async {
  final s = ref.read(settingsProvider).s;
  final sure = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Night.surface,
      title: Text(s.signOutTitle),
      content: Text(s.signOutBody, style: const TextStyle(height: 1.5)),
      actions: [
        TextButton(key: const ValueKey('signout-cancel'), onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
        TextButton(key: const ValueKey('signout-confirm'), onPressed: () => Navigator.pop(ctx, true), child: Text(s.signOut)),
      ],
    ),
  );
  if (sure == true) await ref.read(authProvider.notifier).signOut();
}
