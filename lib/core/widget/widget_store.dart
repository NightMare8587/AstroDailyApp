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

  static final _laterPicture = RegExp(r'day_widget_\d{4}\.png$');

  static Future<List<File>> _laterPictures(Directory d) async => [await for (final f in d.list()) if (f is File && _laterPicture.hasMatch(f.path)) f];

  /// Saves the pictures, by the HHmm from which each holds, and the date they are for (written last, so the widget never
  /// pairs a new date with an old picture). The one from midnight is day_widget.png.
  static Future<void> save(Map<String, Uint8List> pngByFrom, String isoDate) async {
    final d = await _dir();
    final kept = <String>{};
    for (final MapEntry(key: from, value: png) in pngByFrom.entries) {
      final path = from == '0000' ? '${d.path}/day_widget.png' : '${d.path}/day_widget_$from.png';
      await File(path).writeAsBytes(png, flush: true);
      kept.add(path);
    }
    for (final f in await _laterPictures(d)) {
      if (!kept.contains(f.path)) await f.delete();
    }
    await File('${d.path}/day_widget.date').writeAsString(isoDate, flush: true);
    await _poke();
  }

  /// Removes what every widget shows (on sign-out), so the next person to use the phone never sees it. All the files go
  /// first, then the widgets are told: one that cannot be told must not keep the others' pictures.
  static Future<void> clear() async {
    final d = await _dir();
    for (final file in [
      File('${d.path}/day_widget.date'),
      File('${d.path}/day_widget.png'),
      ...await _laterPictures(d),
      File('${d.path}/planet_widget.date'),
      for (var i = 0; i < 5; i++) File('${d.path}/planet_widget_$i.png'),
      ...await _colourPictures(d),
      File('${d.path}/colour_widget.for'),
    ]) {
      if (await file.exists()) await file.delete();
    }
    for (final poke in [_poke, _pokePlanets, _pokeColour]) {
      try {
        await poke();
      } catch (_) {} // it looks again by itself, and finds nothing
    }
  }

  static final _colourPicture = RegExp(r'colour_widget_[\d_-]+\.png(\.part)?$'); // .part: one left half-written

  static Future<List<File>> _colourPictures(Directory d) async =>
      [await for (final f in d.list()) if (f is File && _colourPicture.hasMatch(f.path)) f];

  /// Saves the "Colour and more" pictures, named by date and the time from which each holds; the widget picks by name.
  /// Each is put in place whole, and pictures that are no longer sent are removed, with any half-written ones.
  static Future<void> saveColour(Map<String, Uint8List> pngByName) async {
    if (pngByName.isEmpty) return;
    final d = await _dir();
    final kept = <String>{};
    for (final MapEntry(key: name, value: png) in pngByName.entries) {
      final path = '${d.path}/colour_widget_$name.png';
      final part = File('$path.part');
      await part.writeAsBytes(png, flush: true);
      await part.rename(path);
      kept.add(path);
    }
    for (final f in await _colourPictures(d)) {
      if (!kept.contains(f.path)) await f.delete();
    }
    await _pokeColour();
  }

  /// Whether a "Colour and more" widget is on the home screen (it leaves a marker file, like the planet one).
  static Future<bool> colourWidgetPresent() async => File('${(await _dir()).path}/colour_widget.present').exists();

  /// Whose pictures these are (person, language, city, sign): when that changes, the old ones must not stay.
  static Future<void> claimColour(String owner) async {
    final file = File('${(await _dir()).path}/colour_widget.for');
    if (await file.exists()) {
      if (await file.readAsString() == owner) return;
      await clearColour();
    }
    await file.writeAsString(owner, flush: true);
  }

  static Future<void> clearColour() async {
    final d = await _dir();
    for (final f in [...await _colourPictures(d), File('${d.path}/colour_widget.for')]) {
      if (await f.exists()) await f.delete();
    }
    await _pokeColour();
  }

  static Future<void> _pokeColour() => const AndroidIntent(action: _refresh, package: _pkg, componentName: '$_pkg.ColourWidgetProvider').sendBroadcast();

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
