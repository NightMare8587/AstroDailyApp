import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../notifications/quick_ask.dart';
import '../state/auth.dart';
import '../state/billing.dart';
import '../state/providers.dart';
import 'analytics.dart';

final analyticsSessionProvider = Provider<void>((ref) {
  ref.listen(
    authProvider.select(
      (auth) => auth.signedIn && auth.user?.consented == true,
    ),
    (_, agreed) => ref.read(analyticsProvider).setCollecting(agreed),
    fireImmediately: true,
  );
});

final analyticsUserPropertiesProvider = Provider<void>((ref) {
  final owner = ref.watch(
    authProvider.select(
      (auth) => auth.user?.consented == true ? auth.user?.id : null,
    ),
  );
  if (owner == null) return;

  final analytics = ref.read(analyticsProvider);
  String? yesNo(bool? value) => value == null ? null : (value ? 'yes' : 'no');
  String? onOff(bool? value) => value == null ? null : (value ? 'on' : 'off');

  ref.listen(
    subscriptionProvider.select((sub) => sub.asData?.value.premium),
    (_, premium) => analytics.userProperty('premium', premium?.toString()),
    fireImmediately: true,
  );
  ref.listen(
    birthDetailsPresentProvider,
    (_, present) => analytics.userProperty('birth_details', yesNo(present)),
    fireImmediately: true,
  );
  ref.listen(
    quickAskEnabledProvider,
    (_, on) => analytics.userProperty('quick_ask', onOff(on)),
    fireImmediately: true,
  );
  // At each opening of the app: does the phone allow our notifications? Only reads the setting, never asks for it.
  final push = ref.read(pushServiceProvider);
  if (push != null) {
    Future<void> record() async {
      try {
        final allowed = await push.notificationsAllowed();
        if (ref.mounted) analytics.event(AnalyticsEvent.notificationState, {'allowed': allowed ? 'yes' : 'no'});
      } catch (_) {
        // measuring must never get in the way of the app
      }
    }

    record();
    final openings = _Openings(record);
    WidgetsBinding.instance.addObserver(openings);
    ref.onDispose(() => WidgetsBinding.instance.removeObserver(openings));
  }

  ref.listen(
    notificationStatusProvider.select((status) => status.value),
    (_, allowed) => analytics.userProperty('notifications', onOff(allowed)),
    fireImmediately: true,
  );
});

/// Calls [opened] when the app comes back from the background (not when a dialog over it closes).
class _Openings with WidgetsBindingObserver {
  _Openings(this.opened);
  final void Function() opened;
  var _away = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden || state == AppLifecycleState.paused) _away = true;
    if (state == AppLifecycleState.resumed && _away) {
      _away = false;
      opened();
    }
  }
}

final birthDetailsPresentProvider = Provider<bool?>((ref) {
  final birthDate = ref.watch(
    authProvider.select((auth) => auth.user?.dateOfBirth),
  );
  if (birthDate?.isNotEmpty == true) return true;
  return ref
      .watch(profilesProvider)
      .value
      ?.any((profile) => profile.label == 'Me');
});
