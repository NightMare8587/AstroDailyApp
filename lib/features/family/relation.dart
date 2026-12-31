import 'package:flutter/material.dart';

import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';

/// The relations the server knows, in the order they are offered.
const relations = ['spouse', 'mother', 'father', 'son', 'daughter', 'brother', 'sister', 'grandparent', 'friend', 'other'];

/// The word for a relation; null when none was given or a newer server sent one this app does not know.
String? relationName(Strings s, String? relation) => switch (relation) {
      'spouse' => s.relationSpouse,
      'mother' => s.relationMother,
      'father' => s.relationFather,
      'son' => s.relationSon,
      'daughter' => s.relationDaughter,
      'brother' => s.relationBrother,
      'sister' => s.relationSister,
      'grandparent' => s.relationGrandparent,
      'friend' => s.relationFriend,
      'other' => s.relationOther,
      _ => null,
    };

/// Asks how the person is related. Returns the choice, '' when the chosen one was tapped again to clear it, and null
/// when the sheet was closed.
Future<String?> pickRelation(BuildContext context, Strings s, String? selected) => showModalBottomSheet<String>(
      context: context,
      backgroundColor: Night.surface,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(s.familyRelationAsk, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final r in relations)
                ChoiceChip(
                  key: ValueKey('relation-$r'),
                  label: Text(relationName(s, r)!),
                  selected: r == selected,
                  showCheckmark: false,
                  backgroundColor: Night.surfaceRaised,
                  selectedColor: Colors.white,
                  labelStyle: TextStyle(fontWeight: FontWeight.w700, color: r == selected ? Night.night950 : Night.text),
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  onSelected: (_) => Navigator.of(sheet).pop(r == selected ? '' : r),
                ),
            ]),
          ]),
        ),
      ),
    );
