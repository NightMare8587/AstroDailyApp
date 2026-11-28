import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/auth.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../auth/launch_screen.dart';
import '../auth/setup_screen.dart';
import 'shell.dart';

/// Decides what the person sees: the sky while we check the saved session, the launch screen when signed out,
/// the setup page after sign-in and consent (once), otherwise the app. The consent screen is shown by [Shell].
class Root extends ConsumerWidget {
  const Root({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(authProvider.select((a) => a.status));
    final needsSetup = ref.watch(authProvider.select((a) => a.needsSetup));
    if (status == AuthStatus.loading) {
      return const Scaffold(
        backgroundColor: Night.night950,
        body: StarryBackground(child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)))),
      );
    }
    if (status == AuthStatus.signedOut) return const LaunchScreen();
    if (needsSetup) return const SetupScreen();
    ref.watch(widgetSyncProvider); // keeps the home-screen widget in step with today's card (Android only)
    return const Shell();
  }
}
