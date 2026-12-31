import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/models.dart';
import '../../core/state/auth.dart';
import '../../core/state/people.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../auth/birth_details_page.dart';
import 'delete_person.dart';
import 'family_parts.dart';
import 'person_row.dart';

/// The saved people other than the user: add, change and delete them.
class FamilyPage extends ConsumerStatefulWidget {
  const FamilyPage({super.key});
  @override
  ConsumerState<FamilyPage> createState() => _FamilyPageState();
}

class _FamilyPageState extends ConsumerState<FamilyPage> {
  final _deleting = <String>{};

  void _open(BirthProfile? person) => Navigator.of(context)
      .push(MaterialPageRoute<BirthProfile>(builder: (_) => BirthDetailsPage(other: true, family: true, saveLabel: person == null ? ref.read(settingsProvider).s.save : null, edit: person)));

  /// Without a "Me" the next person saved would be taken for the user, so their own details are asked for first.
  Future<void> _add(List<BirthProfile> all) async {
    if (ownProfile(all) == null) {
      final own = await Navigator.of(context).push<BirthProfile>(MaterialPageRoute(builder: (_) => const BirthDetailsPage(ownFirst: true)));
      if (own == null || !mounted || all.length + 1 >= maxSavedPeople) return; // went back, or no room is left
    }
    _open(null);
  }

  Future<void> _delete(BirthProfile person) async {
    if (!await confirmDeletePerson(context, ref.read(settingsProvider).s, person.label) || !mounted) return;
    setState(() => _deleting.add(person.id));
    await deletePerson(ref, person);
    if (mounted) setState(() => _deleting.remove(person.id));
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).s;
    final profiles = ref.watch(profilesProvider);
    final all = profiles.value;
    final family = familyOf(all ?? const []);
    final Widget body;
    if (all == null) {
      body = profiles.hasError && !profiles.isLoading
          ? FamilyLoadFailed(onRetry: () => ref.invalidate(profilesProvider))
          : const Center(child: CircularProgressIndicator());
    } else {
      final full = all.length >= maxSavedPeople;
      body = Column(children: [
        Expanded(
          child: family.isEmpty
              ? const FamilyEmpty()
              : ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 12), children: [
                  for (final p in family)
                    PersonRow(person: p, busy: _deleting.contains(p.id), onTap: () => _open(p), onDelete: () => _delete(p)),
                ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
          child: full
              ? Text(s.familyLimit.replaceAll('{n}', '$maxSavedPeople'),
                  key: const ValueKey('family-limit'), textAlign: TextAlign.center, style: const TextStyle(color: Night.gold, height: 1.4))
              : FamilyAddButton(label: s.personTitle, onTap: () => _add(all)),
        ),
      ]);
    }
    return StarryScaffold(title: Text(s.familyTitle), body: body);
  }
}
