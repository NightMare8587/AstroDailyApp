import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/theme/tokens.dart';
import 'sky_sensor.dart';
import 'solar_model.dart';

const _solarAsset = 'assets/solar/index.html';

class SolarWebCallbacks {
  const SolarWebCallbacks({required this.onMessage, required this.onFailed});
  final ValueChanged<String> onMessage;
  final VoidCallback onFailed;
}

/// The small part of the solar web view the page needs, so tests can replace it without a phone.
abstract class SolarWebController {
  Widget build(BuildContext context);
  Future<void> configure(SolarConfig config);
  Future<void> setLocation(SolarLocation? location);
  Future<void> setSensor(SkyOrientation orientation);
  Future<bool> handleBack();
  Future<void> pause();
  Future<void> resume();
  Future<void> reload();
  void dispose();
}

typedef SolarWebFactory = SolarWebController Function(SolarWebCallbacks callbacks);

final solarWebFactoryProvider = Provider<SolarWebFactory>((ref) => (callbacks) => WebViewSolarController(callbacks));

class WebViewSolarController implements SolarWebController {
  WebViewSolarController(this._callbacks) {
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Night.night950)
      ..addJavaScriptChannel('SolarBridge', onMessageReceived: (message) => _callbacks.onMessage(message.message))
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (request) =>
            allowSolarNavigation(request.url) ? NavigationDecision.navigate : NavigationDecision.prevent,
        onPageFinished: (_) {
          _loaded = true;
          _flush();
        },
        onWebResourceError: (error) {
          if ((error.isForMainFrame ?? true) && !_disposed) _callbacks.onFailed();
        },
      ))
      ..loadFlutterAsset(_solarAsset);
  }

  late final WebViewController _web;
  final SolarWebCallbacks _callbacks;
  bool _loaded = false;
  bool _disposed = false;
  SolarConfig? _pending;
  SolarConfig? _last;
  SolarLocation? _location;
  bool _hasLocation = false;

  @override
  Widget build(BuildContext context) => WebViewWidget(key: const ValueKey('solar-webview'), controller: _web);

  @override
  Future<void> configure(SolarConfig config) {
    _last = config;
    _pending = config;
    return _flush();
  }

  Future<void> _flush() async {
    if (_disposed || !_loaded || _pending == null) return;
    final config = _pending!;
    _pending = null;
    try {
      await _web.runJavaScript('window.solarApp && window.solarApp.configure(${jsonEncode(config.toJson())});');
    } on Object {
      if (!_disposed) _callbacks.onFailed();
    }
    await _flushLocation();
  }

  @override
  Future<bool> handleBack() async {
    if (_disposed || !_loaded) return false;
    try {
      final result = await _web.runJavaScriptReturningResult(
        'window.solarApp && window.solarApp.handleBack ? window.solarApp.handleBack() : false',
      );
      return result == true || result == 'true';
    } on Object {
      return false;
    }
  }

  @override
  Future<void> setLocation(SolarLocation? location) {
    _location = location;
    _hasLocation = true;
    return _flushLocation();
  }

  Future<void> _flushLocation() async {
    if (_disposed || !_loaded || !_hasLocation) return;
    _hasLocation = false;
    try {
      await _web.runJavaScript('window.solarApp && window.solarApp.setLocation && window.solarApp.setLocation(${jsonEncode(_location?.toJson())});');
    } on Object {
      // A lost location message is harmless: the page simply asks again on the next Where tap.
    }
  }

  @override
  Future<void> setSensor(SkyOrientation orientation) =>
      _run('window.solarApp && window.solarApp.setSensor && window.solarApp.setSensor(${jsonEncode(orientation.toJson())});');

  @override
  Future<void> pause() => _run('window.solarApp && window.solarApp.pause();');

  @override
  Future<void> resume() => _run('window.solarApp && window.solarApp.resume();');

  Future<void> _run(String script) async {
    if (_disposed || !_loaded) return;
    try {
      await _web.runJavaScript(script);
    } on Object {
      // The view may already be going away; a pause or resume that is lost is harmless.
    }
  }

  @override
  Future<void> reload() {
    _loaded = false;
    _pending = _last;
    return _web.loadFlutterAsset(_solarAsset);
  }

  @override
  void dispose() {
    _disposed = true;
  }
}
