import 'dart:convert';

import '../../core/api/chat.dart';
import '../../core/i18n/friendly_date.dart';
import '../../core/i18n/strings.dart';

/// Bodies that have a Vedic role in the solar card; Earth and the outer planets do not.
const solarRoles = {'Sun', 'Moon', 'Mars', 'Mercury', 'Jupiter', 'Venus', 'Saturn', 'Rahu', 'Ketu'};

/// The sky's moon sign is 1..12 (Aries = 1); the solar page uses 0..11 (Aries = 0).
int? solarMoonSign(int? skyMoonSign) {
  if (skyMoonSign == null || skyMoonSign < 1 || skyMoonSign > 12) return null;
  return skyMoonSign - 1;
}

/// What the app tells the solar page after it loads.
class SolarConfig {
  const SolarConfig({required this.language, required this.moonSign, required this.premium});
  final String language;
  final int? moonSign;
  final bool premium;

  Map<String, Object?> toJson() => {'language': language, 'moonSign': moonSign, 'premium': premium};

  @override
  bool operator ==(Object other) =>
      other is SolarConfig && other.language == language && other.moonSign == moonSign && other.premium == premium;

  @override
  int get hashCode => Object.hash(language, moonSign, premium);
}

sealed class SolarMessage {
  const SolarMessage();
}

class SolarReady extends SolarMessage {
  const SolarReady();
}

class SolarFailed extends SolarMessage {
  const SolarFailed(this.reason);
  final String reason;
}

class SolarPremium extends SolarMessage {
  const SolarPremium(this.control);
  final String control;
}

class SolarAsk extends SolarMessage {
  const SolarAsk(this.body, this.date, {this.label, this.note});
  final String body;
  final String date;
  final String? label;
  final String? note;
}

class SolarWhere extends SolarMessage {
  const SolarWhere();
}

class SolarWhereTap extends SolarMessage {
  const SolarWhereTap();
}

class SolarPickCity extends SolarMessage {
  const SolarPickCity();
}

class SolarNeedSensor extends SolarMessage {
  const SolarNeedSensor(this.active);
  final bool active;
}

class SolarHaptic extends SolarMessage {
  const SolarHaptic();
}

class SolarLayerChange extends SolarMessage {
  const SolarLayerChange(this.layer, this.on);
  final String layer;
  final bool on;
}

class SolarUnknown extends SolarMessage {
  const SolarUnknown();
}

/// Where the person is looking from: coarse coordinates used only on the phone for the sky view.
class SolarLocation {
  const SolarLocation({required this.name, required this.latitude, required this.longitude});
  final String name;
  final double latitude;
  final double longitude;

  Map<String, Object?> toJson() => {'name': name, 'lat': latitude, 'lon': longitude};
}

SolarMessage parseSolarMessage(String raw) {
  final Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException {
    return const SolarUnknown();
  }
  if (decoded is! Map<String, dynamic>) return const SolarUnknown();
  return switch (decoded['type']) {
    'ready' => const SolarReady(),
    'failed' => SolarFailed(decoded['reason'] is String ? decoded['reason'] as String : 'unknown'),
    'premium' => SolarPremium(decoded['control'] is String ? decoded['control'] as String : 'date'),
    'ask' => SolarAsk(
        decoded['body'] is String ? decoded['body'] as String : '',
        decoded['date'] is String ? decoded['date'] as String : '',
        label: decoded['label'] is String ? decoded['label'] as String : null,
        note: decoded['note'] is String ? decoded['note'] as String : null,
      ),
    'where' => const SolarWhere(),
    'where_tap' => const SolarWhereTap(),
    'pick_city' => const SolarPickCity(),
    'need_sensor' => SolarNeedSensor(decoded['active'] == true),
    'haptic' => const SolarHaptic(),
    'layer' => SolarLayerChange(
        decoded['layer'] is String ? decoded['layer'] as String : '',
        decoded['on'] == true,
      ),
    _ => const SolarUnknown(),
  };
}

const _solarPlanetHi = {
  'Sun': 'सूर्य', 'Moon': 'चंद्र', 'Mars': 'मंगल', 'Mercury': 'बुध', 'Jupiter': 'गुरु',
  'Venus': 'शुक्र', 'Saturn': 'शनि', 'Rahu': 'राहु', 'Ketu': 'केतु',
};

/// What Dhruv is told when the person asks about the selected body, star or sign on [date]. Null for Earth or an
/// unknown body without a label. Stars and signs keep the existing planet topic shape.
AskTopic? solarAskTopic({required String body, required String date, required Strings s, String? label, String? note}) {
  final id = body.trim();
  final customLabel = label?.trim();
  if (id.isEmpty || id == 'Earth') return null;
  if (!solarRoles.contains(id) && (customLabel == null || customLabel.isEmpty)) return null;
  final day = date.trim();
  final name = customLabel != null && customLabel.isNotEmpty
      ? customLabel
      : (s.lang == 'hi' ? (_solarPlanetHi[id] ?? id) : id);
  final customNote = note?.trim();
  return AskTopic(
    source: 'planet',
    label: day.isEmpty ? name : '$name, ${friendlyDate(day, s.lang)}',
    note: customNote != null && customNote.isNotEmpty
        ? customNote
        : (day.isEmpty ? '$id was selected in the solar system view.' : '$id was selected in the solar system view for $day.'),
    starters: s.askStarters('planet'),
  );
}

/// May the solar web view go anywhere? Only its own bundled asset (and the blank page it may start on).
bool allowSolarNavigation(String url) {
  if (url == 'about:blank') return true;
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'file') return false;
  return uri.path.endsWith('/assets/solar/index.html') || uri.path == 'assets/solar/index.html';
}
