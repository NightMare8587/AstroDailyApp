import 'package:flutter/services.dart';

/// Asks Android to put the widget on the home screen (the system shows its own "add" prompt). Android only; some
/// launchers do not support it, and then [request] returns false.
abstract class WidgetPinner {
  Future<bool> request();
}

class AndroidWidgetPinner implements WidgetPinner {
  static const _channel = MethodChannel('astrodaily/widget_pin');

  @override
  Future<bool> request() async {
    try {
      return await _channel.invokeMethod<bool>('request') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
