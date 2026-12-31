import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/models.dart';
import 'auth.dart';
import 'chart.dart';

/// How many people the server keeps for one account, the user included.
const maxSavedPeople = 10;

/// The user's own profile when one is really marked as theirs. Unlike [primaryProfile] it does not fall back to the
/// oldest, which may be anyone.
BirthProfile? ownProfile(List<BirthProfile> profiles) => profiles.where((p) => p.label == 'Me').firstOrNull;

/// Everyone saved except the user. With no "Me" (some older accounts) everyone is listed, so nobody is out of sight.
List<BirthProfile> familyOf(List<BirthProfile> profiles) {
  final me = ownProfile(profiles);
  return [for (final p in profiles) if (p.id != me?.id) p];
}

/// After a person was added, changed or removed: everything that was worked out from the saved people is asked for again.
/// Takes the container, so it still happens when the page was left while the server was answering.
void refreshPeople(ProviderContainer ref, {required String changedId, bool removed = false}) {
  if (removed && ref.read(chartProfileProvider) == changedId) ref.read(chartProfileProvider.notifier).select(null);
  ref.invalidate(kundliProvider(changedId));
  ref.invalidate(chartKindDataProvider);
  ref.invalidate(matchProvider);
  ref.invalidate(matchSummaryProvider);
  ref.invalidate(profilesProvider);
}
