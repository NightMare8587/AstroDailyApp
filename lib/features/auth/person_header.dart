import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/models.dart';
import '../../core/state/auth.dart';
import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../chart/match_pair_circles.dart';
import 'person_cards.dart';

/// The top of the add-person form: the two of you when it leads to a match, else the person's initial.
class PersonHeader extends ConsumerWidget {
  const PersonHeader({super.key, required this.name, required this.family, required this.ready});
  final String name;
  final bool family, ready;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    int? mySign;
    if (!family) {
      final me = primaryProfile(ref.watch(profilesProvider).value ?? const <BirthProfile>[]);
      final raw = me?.moonSign ?? (me != null && me.exact ? ref.watch(kundliProvider(me.id)).value?.planet('Moon').sign.number : null) ?? settings.rashi;
      mySign = (raw != null && raw >= 1 && raw <= 12) ? raw : null;
    }
    return Column(children: [
      const SizedBox(height: 4),
      if (family) PersonInitial(name: name) else MatchPairCircles(mySign: mySign, themInitial: firstLetter(name)),
      const SizedBox(height: 14),
      Text(
        family ? s.familyAddLead : (ready ? s.addPersonReady(name.trim()) : s.addPersonLead),
        key: const ValueKey('add-person-lead'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13.5, color: Night.muted, height: 1.35),
      ),
      const SizedBox(height: 18),
    ]);
  }
}
