import 'package:intl/intl.dart';

/// A friendly localized date for chat topic labels: "25 Dec" / "25 दिस॰". Falls back to the raw date when it cannot
/// be parsed or locale data is missing.
String friendlyDate(String raw, String lang) {
  final d = DateTime.tryParse(raw.trim());
  if (d == null) return raw;
  try {
    return DateFormat('d MMM', lang == 'hi' ? 'hi' : 'en').format(d);
  } catch (_) {
    return raw;
  }
}
