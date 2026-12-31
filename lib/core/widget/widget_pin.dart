import 'package:flutter/services.dart';

/// Our home-screen widgets on the Android side. A widget is named by its id: 'colour', 'day' or 'planets'. Android only.
abstract class WidgetPinner {
  /// Asks Android to put this widget on the home screen (the system shows its own "add" prompt). Some launchers do not
  /// support it, and then this returns false.
  Future<bool> request(String widget);

  /// The ids of our widgets already on a home screen. Null when the phone cannot say.
  Future<Set<String>?> placed();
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
