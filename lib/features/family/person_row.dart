import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/models.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../auth/person_cards.dart';
import 'relation.dart';

/// One saved person: name, relation and birth date, what is still missing, and a delete button.
class PersonRow extends ConsumerWidget {
  const PersonRow({super.key, required this.person, required this.busy, required this.onTap, required this.onDelete});
  final BirthProfile person;
  final bool busy;
  final VoidCallback onTap, onDelete;

  String _date(String lang) {
    final d = DateTime.tryParse(person.birthDate);
    if (d == null) return person.birthDate;
    try {
      return DateFormat('d MMM y', lang == 'hi' ? 'hi' : 'en').format(d);
    } catch (_) {
      return person.birthDate;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final relation = relationName(s, person.relation);
    final missing = [
      if (!person.timeKnown) s.familyNoTime,
      if (person.placeApproximate || (person.placeName ?? '').isEmpty) s.familyNoCity,
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Night.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Night.line)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('family-person-${person.id}'),
          onTap: busy ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 4, 14),
            child: Row(children: [
              PersonInitial(name: person.label, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(person.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text([?relation, _date(settings.lang)].join(' · '), style: const TextStyle(fontSize: 12.5, color: Night.muted)),
                  for (final line in missing) Text(line, style: const TextStyle(fontSize: 12.5, color: Night.gold)),
                ]),
              ),
              busy
                  ? const Padding(padding: EdgeInsets.all(14), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))
                  : IconButton(
                      key: ValueKey('family-delete-${person.id}'),
                      tooltip: s.familyDelete,
                      onPressed: onDelete,
                      icon: const Icon(Icons.delete_outline_rounded, color: Night.muted),
                    ),
            ]),
          ),
        ),
      ),
    );
  }
}
