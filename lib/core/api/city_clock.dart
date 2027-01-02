import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

final _locations = (() {
  tzdata.initializeTimeZones();
  return tz.timeZoneDatabase.locations;
})();

DateTime cityClock(DateTime instant, String zone) {
  final location = _locations[zone];
  return location == null
      ? instant.toLocal()
      : tz.TZDateTime.from(instant, location);
}
