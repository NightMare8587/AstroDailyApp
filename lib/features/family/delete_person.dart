import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/models.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/people.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../../core/toast.dart';

Future<bool> confirmDeletePerson(BuildContext context, Strings s, String name) async {
  final sure = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Night.surface,
      scrollable: true,
      title: Text(s.familyDeleteTitle.replaceAll('{name}', name)),
      content: Text(s.familyDeleteBody, style: const TextStyle(height: 1.5)),
      actions: [
        TextButton(key: const ValueKey('family-delete-cancel'), onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
        TextButton(
          key: const ValueKey('family-delete-confirm'),
          style: TextButton.styleFrom(foregroundColor: Night.rose),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(s.familyDelete),
        ),
      ],
    ),
  );
  return sure == true;
}

Future<void> deletePerson(WidgetRef ref, BirthProfile person) async {
  final s = ref.read(settingsProvider).s;
  final toaster = ref.read(toasterProvider);
  final container = ProviderScope.containerOf(ref.context, listen: false);
  try {
    await ref.read(apiClientProvider).deleteProfile(person.id);
  } catch (_) {
    toaster.error(s.familyDeleteFailed);
    return;
  }
  refreshPeople(container, changedId: person.id, removed: true);
  toaster.success(s.familyDeleted.replaceAll('{name}', person.label));
}
