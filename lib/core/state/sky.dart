import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/sky.dart';
import 'auth.dart';
import 'providers.dart';

/// The sky ahead for the signed-in person. Empty (and no request) while signed out.
final skyEventsProvider = FutureProvider.autoDispose<SkyEvents>((ref) async {
  if (!ref.watch(authProvider).signedIn) return const SkyEvents(moonSign: null, events: []);
  return ref.watch(apiClientProvider).skyEvents();
});
