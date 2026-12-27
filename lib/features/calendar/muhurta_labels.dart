import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';

const muhurtaTasks = [
  'travel',
  'business',
  'vehicle',
  'housewarming',
  'property',
];

String muhurtaTaskName(Strings s, String id) => switch (id) {
  'travel' => s.taskTravel,
  'business' => s.taskBusiness,
  'vehicle' => s.taskVehicle,
  'housewarming' => s.taskHousewarming,
  _ => s.taskProperty,
};

Color ratingColor(String rating) => switch (rating) {
  'best' => Night.teal,
  'good' => Night.cyan,
  'okay' => Night.gold,
  _ => Night.rose,
};

String muhurtaRatingName(Strings s, String rating) => switch (rating) {
  'best' => s.rateBest,
  'good' => s.rateGood,
  'okay' => s.rateOkay,
  _ => s.rateAvoid,
};

String formatMuhurtaDate(String pattern, DateTime d, String lang) {
  try {
    return DateFormat(pattern, lang == 'hi' ? 'hi' : 'en').format(d);
  } catch (_) {
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}'; // locale data missing
  }
}
