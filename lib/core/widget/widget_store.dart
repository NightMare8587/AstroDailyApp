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
  }

  static Future<void> _poke() => const AndroidIntent(action: _refresh, package: _pkg, componentName: '$_pkg.DayWidgetProvider').sendBroadcast();
}
