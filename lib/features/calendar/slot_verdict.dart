import '../../core/api/muhurta.dart';

/// The one answer for a choghadiya slot, from best to worst.
enum SlotVerdict { veryGood, good, smallThings, goEasy, noNewStarts }

extension SlotVerdictKind on SlotVerdict {
  bool get isBad => this == SlotVerdict.goEasy || this == SlotVerdict.noNewStarts;
}

/// Less than this is two spans touching, or rounding.
const _slack = Duration(minutes: 2);

/// Rahu Kaal, Yamaganda and Gulika Kaal that cover part of [slot].
List<DaySpan> cautionsIn(ChoghadiyaSlot slot, List<DaySpan> spans) => [
      for (final x in spans)
        if (const {'rahu_kaal', 'yamaganda', 'gulika_kaal'}.contains(x.key) &&
            (x.endAt.isBefore(slot.endAt) ? x.endAt : slot.endAt)
                    .difference(x.startAt.isAfter(slot.startAt) ? x.startAt : slot.startAt) >
                _slack)
          x,
    ];

/// Caution always wins. Agrees with the server's best-time rule: a best window never lies in a bad slot.
/// The English name is the key (the API sends no other); an unknown one goes by the slot's nature.
SlotVerdict slotVerdict(ChoghadiyaSlot slot, List<DaySpan> spans) {
  final cautions = cautionsIn(slot, spans);
  if (cautions.any((x) => x.key == 'rahu_kaal')) return SlotVerdict.noNewStarts;
  if (cautions.isNotEmpty) return SlotVerdict.goEasy;
  return switch (slot.name.en) {
    'Rog' || 'Kaal' || 'Udveg' => SlotVerdict.goEasy,
    'Amrit' => SlotVerdict.veryGood,
    'Shubh' || 'Labh' => SlotVerdict.good,
    'Char' => SlotVerdict.smallThings,
    _ => switch (slot.nature) {
        'good' => SlotVerdict.good,
        'neutral' => SlotVerdict.smallThings,
        _ => SlotVerdict.goEasy,
      },
  };
}
