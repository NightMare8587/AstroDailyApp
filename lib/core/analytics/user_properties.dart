import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../notifications/quick_ask.dart';
import '../state/auth.dart';
import '../state/billing.dart';
import '../state/providers.dart';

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
  ref.listen(
    notificationStatusProvider.select((status) => status.value),
    (_, allowed) => analytics.userProperty('notifications', onOff(allowed)),
    fireImmediately: true,
  );
});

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
