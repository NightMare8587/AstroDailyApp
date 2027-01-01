import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_moments/app_moments.dart';
import '../../core/notifications/quick_ask.dart';
import '../../core/reminders/local_reminders.dart';
import '../../core/state/auth.dart';
import '../../core/state/billing.dart';
import '../../core/state/decision.dart';
import '../../core/state/phone_country.dart';
import '../../core/state/providers.dart';
import '../../core/state/purchase_note.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../auth/launch_screen.dart';
import '../auth/setup_screen.dart';
import '../decision/decision_flow.dart';
import '../decision/open_start_flow.dart';
import '../premium/purchase.dart';
import 'shell.dart';

/// Decides what the person sees: the sky while we check the saved session, the launch screen when signed out,
/// the setup page after sign-in and consent (once), otherwise the app. The consent screen is shown by [Shell].
/// A new account behind the hard paywall gets [DecisionFlow] in place of the app until it has a trial or subscription.
class Root extends ConsumerStatefulWidget {
  const Root({super.key});

  @override
  ConsumerState<Root> createState() => _RootState();
}

class _RootState extends ConsumerState<Root> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _countPurchase();
      _reportEarlyView();
    });
  }

  /// A payment made here may have gone through without the app hearing of it (it was restarted, or only the server was
  /// told). Asks only while such a purchase is pending.
  void _countPurchase() {
    if (!mounted) return;
    final id = ref.read(authProvider).user?.id;
    if (id != null && ref.read(purchaseNotesProvider).pendingFor(id)) unawaited(ref.read(subscriptionProvider.notifier).checkPending());
  }

  void _reportEarlyView() {
    if (!mounted) return;
    final user = ref.read(authProvider).user;
    if (user != null && user.openStart) unawaited(syncEarlyPaywall(ref, user));
  }

  /// A trial can end, or be bought, while the app is away. Does nothing for accounts without the hard paywall.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    unawaited(ref.read(authProvider.notifier).refreshAccess());
    ref.invalidate(dailyCardsSwipedProvider); // a new visit
    // Profiles that could not load (opened offline) are tried again; ones that loaded stay as they are.
    final auth = ref.read(authProvider);
    if (auth.signedIn && !auth.locked && !auth.needsSetup && ref.read(profilesProvider).hasError) ref.invalidate(profilesProvider);
    // Unknown at launch (no signal yet, say): it may be known now.
    if (ref.read(phoneCountryProvider) case AsyncData(value: null)) ref.invalidate(phoneCountryProvider);
    _finishPurchase();
    _countPurchase();
    _reportEarlyView();
  }

  /// Google may refund a purchase it was never told is finished, so one that failed last time is tried again.
  void _finishPurchase() {
    final auth = ref.read(authProvider);
    if (auth.locked || !SubscriptionController.owed(ref.read(sharedPreferencesProvider), auth.user?.id)) return; // locked: [DecisionFlow] does it
    unawaited(recoverPurchases(ref, evenIfPremium: true));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _lockChanged(AuthState? before, AuthState now) {
    // Forget this person's answer now, so the next person to sign in never sees it while theirs loads.
    if (!now.signedIn && (before?.user?.hardPaywall ?? false)) ref.read(decisionProvider);
    final was = before?.locked ?? false;
    if (was == now.locked) return;
    // Nothing opened on the other side of the lock may stay on screen.
    Navigator.of(context).popUntil((route) => route.isFirst);
    // What the phone knew is out of date either way: a trial may have ended, or a payment may have reached the server.
    ref.invalidate(subscriptionProvider);
    if (now.locked) {
      stopWidgets(ref);
    }
    ref.read(showDatesProvider.notifier).set(
      now.signedIn && !now.locked && now.user!.hardPaywall && ref.read(decisionProvider).value?.answer != null,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(quickAskSyncProvider);
    ref.watch(appMomentsProvider); // records app opens for rating eligibility; does not show anything on launch
    final status = ref.watch(authProvider.select((a) => a.status));
    final user = ref.watch(authProvider.select((a) => a.user));
    final needsSetup = ref.watch(authProvider.select((a) => a.needsSetup));
    // Signing out (or deleting the account) also stops the widget and blanks it, so it never shows the next person.
    ref.listen(authProvider.select((a) => a.status), (prev, next) {
      if (next == AuthStatus.signedOut && prev == AuthStatus.signedIn) unawaited(ref.read(purchaseNotesProvider).clear());
      if (next == AuthStatus.signedOut && prev != AuthStatus.signedOut && prev != null) {
        stopWidgets(ref);
      }
    });
    ref.listen(authProvider, _lockChanged);
    ref.listen(authProvider.select((a) => a.user?.id), (_, id) {
      if (id != null) {
        _finishPurchase();
        _countPurchase();
        _reportEarlyView();
      }
    });
    final locked = ref.watch(authProvider.select((a) => a.locked));
    if (status == AuthStatus.loading) {
      return const Scaffold(
        backgroundColor: Night.night950,
        body: StarryBackground(child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)))),
      );
    }
    if (status == AuthStatus.signedOut) return const LaunchScreen();
    if (needsSetup) return const SetupScreen();
    if (user != null && user.openStart && user.consented &&
        ref.read(sharedPreferencesProvider).getBool(openStartDoneKey(user.id)) != true) {
      return OpenStartFlow(key: ValueKey(user.id), account: user, onDone: () => setState(() {}));
    }
    if (locked || (user?.openStart != true && ref.watch(showDatesProvider))) return const DecisionFlow();
    ref.watch(
      reminderBookProvider,
    ); // keeps app-made reminders in step with the app language (Android only)
    ref.watch(
      widgetSyncProvider,
    ); // keeps the home-screen widget in step with today's card (Android only)
    return const Shell();
  }
}
