import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/services.dart';

/// Our home-screen widgets on the Android side. A widget is named by its id: 'colour', 'day' or 'planets'. Android only.
abstract class WidgetPinner {
  /// Asks Android to put this widget on the home screen (the system shows its own "add" prompt). Some launchers do not
  /// support it, and then this returns false.
  Future<bool> request(String widget);

  /// The ids of our widgets already on a home screen. Null when the phone cannot say.
  Future<Set<String>?> placed();

  /// How many of this widget are on a home screen. Null when the phone cannot say.
  Future<int?> count(String widget);

  /// This app's page in the phone's settings. Does nothing when it cannot be opened.
  Future<void> openAppSettings();
}

class AndroidWidgetPinner implements WidgetPinner {
  static const _channel = MethodChannel('astrodaily/widget_pin');

  @override
  Future<bool> request(String widget) async {
    try {
      return await _channel.invokeMethod<bool>('request', {'widget': widget}) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<int?> count(String widget) async {
    try {
      return await _channel.invokeMethod<int>('count', {'widget': widget});
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<void> openAppSettings() async {
    try {
      await const AndroidIntent(action: 'android.settings.APPLICATION_DETAILS_SETTINGS', data: 'package:com.consumers.astrodaily').launch();
    } catch (_) {} // the steps on the sheet still hold
  }

  @override
  Future<Set<String>?> placed() async {
    try {
      return (await _channel.invokeListMethod<String>('placed'))?.toSet();
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
