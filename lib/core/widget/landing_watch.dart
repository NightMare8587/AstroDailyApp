import 'dart:async';

import 'package:flutter/widgets.dart';

import 'widget_pin.dart';

/// Watches for a widget Android was asked to put on the home screen. The app is never told how that box ended, so it
/// counts that widget again: every second for a while, and whenever the app comes back.
class LandingWatch with WidgetsBindingObserver {
  LandingWatch({required this.pinner, required this.widget, required this.before, required this.absent, required this.onLanded, required this.onNotSeen}) {
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  static const notSeenAfter = 8; // seconds until "not seen" is said, whether or not the app ever left the screen
  static const afterReturn = 2; // the same, once the app is back: some launchers place it a little late
  static const stopAfter = 60; // seconds of looking; after that only a return to the app looks again

  final WidgetPinner pinner;
  final String widget;
  final int? before; // how many there were; null: the phone cannot say
  final bool absent; // with no count: there was none of this widget, so one appearing is the new one
  final VoidCallback onLanded; // at most once
  final VoidCallback onNotSeen; // may be called again and again

  Timer? _timer;
  var _seconds = 0;
  var _notSeenAt = notSeenAfter;
  var _stopAt = stopAfter;
  var _stopped = false;
  var landed = false;

  void _start() => _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        _seconds++;
        if (_seconds >= _stopAt) timer.cancel();
        if (_seconds >= _notSeenAt) onNotSeen();
        unawaited(check());
      });

  Future<void> check() async {
    if (_stopped) return;
    var there = false;
    try {
      final had = before;
      if (had != null) {
        there = (await pinner.count(widget) ?? had) > had;
      } else if (absent) {
        there = (await pinner.placed())?.contains(widget) ?? false;
      }
    } catch (_) {} // looks again next time
    if (_stopped || !there) return;
    landed = true;
    stop();
    onLanded();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || _stopped) return;
    if (_seconds + afterReturn < _notSeenAt) _notSeenAt = _seconds + afterReturn;
    if (_seconds + afterReturn + 1 > _stopAt) _stopAt = _seconds + afterReturn + 1;
    if (!(_timer?.isActive ?? false)) _start();
    unawaited(check());
  }

  void stop() {
    _stopped = true;
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
  }
}
