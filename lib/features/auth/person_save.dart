import 'package:flutter/material.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';
import 'moon_sign_choice_page.dart';

/// What the add-person form holds. [time] is null when it is not known, [place] when the saved one was not changed.
class PersonDraft {
  const PersonDraft({required this.name, required this.date, required this.time, required this.place, required this.relation});
  final String name;
  final String date; // YYYY-MM-DD
  final String? time; // HH:MM
  final Place? place;
  final String? relation;
}

/// The saved birth place cannot be asked about (it is gone from the server's list): it has to be picked again.
class PlaceNeeded implements Exception {}

/// Adds the person, or changes [old] by sending only what differs. Without a birth time, where the Moon may have been
/// in either of two signs, the person is asked. Returns null when they went back from that question.
Future<BirthProfile?> savePerson(BuildContext context, ApiClient api, PersonDraft d, BirthProfile? old) async {
  final newPlace = d.place != null && (old == null || d.place!.id != old.placeId || old.placeApproximate) ? d.place : null;
  final changes = <String, Object?>{
    if (old != null && d.name != old.label) 'label': d.name,
    if (old != null && d.relation != old.relation) 'relation': d.relation,
    if (old != null && d.date != old.birthDate) 'birth_date': d.date,
    if (old != null && d.time != old.birthTime) 'birth_time': d.time,
    if (old != null && newPlace != null) 'place_id': newPlace.id,
  };
  if (old != null && changes.isEmpty) return old;

  int? sign;
  final dateChanged = old != null && d.date != old.birthDate;
  final timeDropped = old != null && old.timeKnown && d.time == null;
  if (d.time == null && (old == null || dateChanged || timeDropped || newPlace != null)) {
    final placeId = newPlace?.id ?? old?.placeId;
    if (placeId == null) throw PlaceNeeded();
    final check = await api.moonSignCheck(
        birthDate: d.date, placeId: placeId, placeApproximate: newPlace == null && (old?.placeApproximate ?? false), firstName: d.name);
    if (check.needsChoice && (old == null || dateChanged || timeDropped || !check.candidates.contains(old.moonSign))) {
      if (!context.mounted) return null;
      sign = await Navigator.of(context)
          .push<int>(MaterialPageRoute(builder: (_) => MoonSignChoicePage(check: check, birthDate: d.date, personName: d.name)));
      if (sign == null) return null;
    }
  }

  if (old == null) {
    return api.createProfile(label: d.name, birthDate: d.date, birthTime: d.time, placeId: d.place!.id, relation: d.relation, moonSign: sign);
  }
  return api.updateProfile(old.id, {...changes, 'moon_sign': ?sign});
}
