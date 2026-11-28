import 'dart:io';
import 'dart:typed_data';

import 'package:android_intent_plus/android_intent.dart';
import 'package:path_provider/path_provider.dart';

/// Where the home-screen widget's picture lives, and how to tell the widget it changed. The app and its background job
/// both use this, so there is one way in. Android only.
class WidgetStore {
  static const _pkg = 'com.consumers.astrodaily';
  static const _refresh = 'com.consumers.astrodaily.REFRESH_WIDGET';

  static Future<Directory> _dir() => getApplicationSupportDirectory(); // the app's files folder, which the widget reads

  /// Saves the picture and the date it is for (written last, so the widget never pairs a new date with an old picture).
  static Future<void> save(Uint8List png, String isoDate) async {
    final d = await _dir();
    await File('${d.path}/day_widget.png').writeAsBytes(png, flush: true);
    await File('${d.path}/day_widget.date').writeAsString(isoDate, flush: true);
    await _poke();
  }

  /// Removes what the widget shows (on sign-out), so the next person to use the phone never sees it.
  static Future<void> clear() async {
    final d = await _dir();
    for (final f in ['day_widget.date', 'day_widget.png']) {
      final file = File('${d.path}/$f');
      if (await file.exists()) await file.delete();
    }
    await _poke();
    await clearPlanets();
  }

  /// Saves the five planet-card pictures and the date they are for (written last, as above).
  static Future<void> savePlanets(List<Uint8List> pngs, String isoDate) async {
    final d = await _dir();
    for (var i = 0; i < pngs.length; i++) {
      await File('${d.path}/planet_widget_$i.png').writeAsBytes(pngs[i], flush: true);
    }
    await File('${d.path}/planet_widget.date').writeAsString(isoDate, flush: true);
    await _pokePlanets();
  }

  /// Whether a "Planet card" widget is on the home screen (the widget leaves a marker file while there is one), so
  /// nothing is drawn or fetched for a widget nobody has.
  static Future<bool> planetWidgetPresent() async => File('${(await _dir()).path}/planet_widget.present').exists();

  static Future<void> clearPlanets() async {
    final d = await _dir();
    for (final f in ['planet_widget.date', for (var i = 0; i < 5; i++) 'planet_widget_$i.png']) {
      final file = File('${d.path}/$f');
      if (await file.exists()) await file.delete();
    }
    await _pokePlanets();
  }

  static Future<void> _pokePlanets() => const AndroidIntent(action: _refresh, package: _pkg, componentName: '$_pkg.PlanetWidgetProvider').sendBroadcast();

  static Future<void> _poke() => const AndroidIntent(action: _refresh, package: _pkg, componentName: '$_pkg.DayWidgetProvider').sendBroadcast();
}
