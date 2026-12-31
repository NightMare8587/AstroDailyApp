import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_moments/app_moments.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../today/today_style.dart';

/// Asks about a hard update at launch and on resume, and keeps Back from doing anything while the app is covered.
/// It sits above [MaterialApp] so that it hears Back before the navigator does.
class UpdateGate extends ConsumerStatefulWidget {
  const UpdateGate({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends ConsumerState<UpdateGate> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // After the first frame: opening the app never waits for the server.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(ref.read(appMomentsProvider.notifier).checkHardUpdate());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(appMomentsProvider.notifier).checkHardUpdate(resume: true));
    }
  }

  bool get _covered => ref.read(appMomentsProvider).updateRequired;

  @override
  Future<bool> didPopRoute() async => _covered;

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) => _covered;

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Covers every route with the "please update" page while a hard update is waiting.
class UpdateCover extends ConsumerWidget {
  const UpdateCover({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final covered = ref.watch(appMomentsProvider.select((m) => m.updateRequired));
    return Stack(fit: StackFit.expand, children: [
      // Always wrapped, so what is underneath keeps its state when the cover comes and goes.
      ExcludeFocus(excluding: covered, child: ExcludeSemantics(excluding: covered, child: child)),
      if (covered) const _UpdatePage(),
    ]);
  }
}

class _UpdatePage extends ConsumerWidget {
  const _UpdatePage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        key: const ValueKey('update-required'),
        backgroundColor: Night.night950,
        body: StarryBackground(
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.system_update_alt_rounded, size: 40, color: Night.cyan),
                  const SizedBox(height: 16),
                  Text(s.updateRequiredTitle, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text(s.updateRequiredBody, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: Night.muted)),
                  const SizedBox(height: 24),
                  GlowButton(
                    key: const ValueKey('update-required-button'),
                    label: s.updateRequiredButton,
                    onTap: () => unawaited(ref.read(appMomentsProvider.notifier).retryHardUpdate()),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
