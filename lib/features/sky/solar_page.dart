import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics.dart';
import '../../core/app_moments/app_moments.dart';
import '../../core/app_moments/moment_rules.dart';
import '../../core/discovery/discovery_rules.dart';
import '../../core/discovery/discovery_service.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/billing.dart';
import '../../core/state/providers.dart';
import '../../core/state/sky.dart';
import '../../core/theme/tokens.dart';
import '../../core/toast.dart';
import '../ask/open_dhruv.dart';
import '../me/city_picker.dart';
import '../premium/paywall_page.dart';
import 'sky_locator.dart';
import 'sky_sensor.dart';
import 'solar_model.dart';
import 'solar_web.dart';

/// The full-screen 3D Sky Explorer shown inside the app.
class SolarPage extends ConsumerStatefulWidget {
  const SolarPage({super.key, required this.source});
  final String source; // where it was opened from: today, sky
  @override
  ConsumerState<SolarPage> createState() => _SolarPageState();
}

class _SolarPageState extends ConsumerState<SolarPage> with WidgetsBindingObserver {
  late final SolarWebController _web;
  SolarConfig? _config;
  bool _ready = false;
  bool _failed = false;
  bool _appPaused = false;
  bool _citySheetOpen = false;
  bool _webPaused = false;
  bool _askingLocation = false;
  bool _sensorWanted = false;
  StreamSubscription<SkyOrientation>? _sensorSub;
  DateTime? _lastSensorSent;
  SkyOrientation? _lastOrientation;
  SolarLocation? _location;
  DateTime? _enteredAt;
  bool _returned = false;

  @override
  void initState() {
    super.initState();
    _enteredAt = ref.read(momentClockProvider)();
    WidgetsBinding.instance.addObserver(this);
    ref.read(analyticsProvider).event(AnalyticsEvent.solarOpen, {'source': widget.source});
    unawaited(ref.read(discoveryProvider.notifier).markOpened(DiscoveryFeature.solar));
    _web = ref.read(solarWebFactoryProvider)(SolarWebCallbacks(onMessage: _onMessage, onFailed: _onFailed));
  }

  @override
  void dispose() {
    _stopSensor();
    WidgetsBinding.instance.removeObserver(this);
    _web.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      if (_appPaused) return;
      _appPaused = true;
      _syncActiveState();
    } else if (state == AppLifecycleState.resumed && _appPaused) {
      _appPaused = false;
      _syncActiveState();
    }
  }

  void _syncActiveState() {
    final shouldPause = _appPaused || _citySheetOpen;
    if (shouldPause == _webPaused) return;
    _webPaused = shouldPause;
    if (shouldPause) {
      _stopSensor();
      unawaited(_web.pause());
    } else {
      unawaited(_web.resume());
      if (_sensorWanted) _startSensor();
    }
  }

  void _onMessage(String raw) {
    if (!mounted) return;
    switch (parseSolarMessage(raw)) {
      case SolarReady():
        if (!_ready) setState(() => _ready = true);
        if (_location != null) unawaited(_web.setLocation(_location));
      case SolarFailed():
        _failed = true;
        _ready = false;
        setState(() {});
      case SolarPremium(:final control):
        _onPremium(control);
      case SolarAsk(:final body, :final date, :final label, :final note):
        final topic = solarAskTopic(body: body, date: date, s: ref.read(settingsProvider).s, label: label, note: note);
        if (topic != null) openDhruvTopic(context, topic);
      case SolarWhereTap():
        ref.read(analyticsProvider).event(AnalyticsEvent.solarWhereTap);
      case SolarWhere():
        unawaited(_requestLocation());
      case SolarPickCity():
        unawaited(_changeCity());
      case SolarNeedSensor(:final active):
        _sensorWanted = active;
        if (active && !_appPaused && !_citySheetOpen) {
          _startSensor();
        } else {
          _stopSensor();
        }
      case SolarHaptic():
        unawaited(HapticFeedback.mediumImpact());
      case SolarLayerChange(:final layer, :final on):
        ref.read(analyticsProvider).event(AnalyticsEvent.solarLayerChange, {'layer': layer, 'on': on ? 1 : 0});
      case SolarUnknown():
        break;
    }
  }

  void _onFailed() {
    if (!mounted) return;
    setState(() {
      _failed = true;
      _ready = false;
    });
  }

  void _onPremium(String control) {
    // One tap can reach us twice (press, then click); never stack a second Premium page.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    ref.read(analyticsProvider).event(AnalyticsEvent.solarLockedTap, {'control': control});
    PaywallPage.openLocked(context, 'solar', source: 'solar');
  }

  void _retry() {
    _sensorWanted = false;
    _stopSensor();
    setState(() {
      _failed = false;
      _ready = false;
    });
    unawaited(_web.reload());
    final config = _config;
    if (config != null) unawaited(_web.configure(config));
  }

  void _startSensor() {
    if (_sensorSub != null || _appPaused || _citySheetOpen || !mounted) return;
    _lastSensorSent = null;
    _lastOrientation = null;
    _sensorSub = ref.read(skySensorProvider).watch().listen((reading) {
      if (!mounted || _appPaused || _citySheetOpen || !_sensorWanted) return;
      final now = DateTime.now();
      final prev = _lastOrientation;
      final changedState = prev == null || prev.available != reading.available || prev.lowAccuracy != reading.lowAccuracy;
      if (!changedState && _lastSensorSent != null && now.difference(_lastSensorSent!).inMilliseconds < 33) return;
      if (!changedState) {
        final dAz = ((reading.azimuth - prev.azimuth + 540) % 360 - 180).abs();
        final dAlt = (reading.altitude - prev.altitude).abs();
        if (math.max(dAz, dAlt) < 0.15) return;
      }
      _lastSensorSent = now;
      _lastOrientation = reading;
      unawaited(_web.setSensor(reading));
      if (!reading.available) _stopSensor();
    });
  }

  void _stopSensor() {
    unawaited(_sensorSub?.cancel());
    _sensorSub = null;
  }

  Future<void> _changeCity() async {
    if (_askingLocation) return;
    _askingLocation = true;
    try {
      final picked = await _pickCityLocation();
      if (!mounted) return;
      if (picked != null) {
        ref.read(analyticsProvider).event(AnalyticsEvent.solarLocationAllowed);
        await _applyLocation(picked);
      } else if (_location == null) {
        await _web.setLocation(null);
      }
    } finally {
      _askingLocation = false;
    }
  }

  /// Coarse location is requested only after the page's "Where to look" action. Nothing is stored, logged, or sent
  /// anywhere except the page running on this phone. Refusal falls back to the app's place search.
  Future<void> _requestLocation() async {
    if (_askingLocation) return;
    _askingLocation = true;
    try {
      final located = await ref.read(skyLocatorProvider).coarse();
      if (!mounted) return;
      if (located != null) {
        ref.read(analyticsProvider).event(AnalyticsEvent.solarLocationAllowed);
        await _applyLocation(located);
        return;
      }
      ref.read(analyticsProvider).event(AnalyticsEvent.solarLocationDenied);
      if (!mounted) return;
      final picked = await _pickCityLocation();
      if (!mounted) return;
      if (picked != null) {
        ref.read(analyticsProvider).event(AnalyticsEvent.solarLocationAllowed);
        await _applyLocation(picked);
      } else if (_location == null) {
        await _web.setLocation(null);
      }
    } catch (_) {
      if (mounted && _location == null) await _web.setLocation(null);
    } finally {
      _askingLocation = false;
    }
  }

  Future<void> _applyLocation(SolarLocation location) async {
    _location = location;
    await _web.setLocation(location);
  }

  Future<SolarLocation?> _pickCityLocation() async {
    final s = ref.read(settingsProvider).s;
    final sheetMaxHeight = MediaQuery.sizeOf(context).height * .55;
    _citySheetOpen = true;
    _syncActiveState();
    try {
      return await showModalBottomSheet<SolarLocation>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Night.surface,
        showDragHandle: true,
        builder: (sheetContext) => SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.solarCityTitle, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: sheetMaxHeight),
                  child: SingleChildScrollView(
                    child: CityPicker(
                      showTitle: false,
                      onPicked: (p) {
                        final lat = p.latitude, lon = p.longitude;
                        if (lat == null || lon == null) {
                          ref.read(toasterProvider).error(s.solarCityFailed, key: const ValueKey('solar-city-failed'));
                          return;
                        }
                        final lang = ref.read(settingsProvider).lang;
                        Navigator.of(sheetContext).pop(SolarLocation(name: p.label(lang), latitude: lat, longitude: lon));
                      },
                    ),
                  ),
                ),
                const _KeyboardInsetSpace(),
              ],
            ),
          ),
        ),
      );
    } finally {
      _citySheetOpen = false;
      if (mounted) _syncActiveState();
    }
  }

  Future<void> _goBack() async {
    var closed = false;
    try {
      closed = await _web.handleBack();
    } catch (_) {}
    if (!mounted || closed) return;
    _onReturned();
    Navigator.of(context).pop();
  }

  void _onReturned() {
    if (_returned) return;
    _returned = true;
    final entered = _enteredAt;
    if (entered == null || !_ready || _failed) return;
    final visit = ref.read(momentClockProvider)().difference(entered);
    if (visit >= MomentRules.solarMinStay) {
      unawaited(ref.read(appMomentsProvider.notifier).triggerReview(ReviewTrigger.solarReturn));
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final config = SolarConfig(
      language: settings.lang,
      moonSign: solarMoonSign(ref.watch(skyEventsProvider).value?.moonSign),
      premium: ref.watch(isPremiumProvider) == true,
    );
    if (config != _config) {
      _config = config;
      unawaited(_web.configure(config));
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          _onReturned();
          return;
        }
        unawaited(_goBack());
      },
      child: Scaffold(
        key: const ValueKey('solar-page'),
        resizeToAvoidBottomInset: false,
        backgroundColor: Night.night950,
        body: Stack(
          children: [
            Positioned.fill(
              child: _failed
                  ? _SolarError(s: s, onRetry: _retry)
                  : _web.build(context),
            ),
            if (!_failed && !_ready)
              const Positioned.fill(
                child: ColoredBox(
                  color: Night.night950,
                  child: Center(child: CircularProgressIndicator(key: ValueKey('solar-loading'))),
                ),
              ),
            Positioned(
              top: 0,
              left: 0,
              child: SafeArea(
                minimum: const EdgeInsets.all(8),
                child: Material(
                  color: const Color(0xCC111529),
                  shape: const CircleBorder(),
                  child: IconButton(
                    key: const ValueKey('solar-back'),
                    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                    onPressed: _goBack,
                    icon: const Icon(Icons.arrow_back_rounded, color: Night.text),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KeyboardInsetSpace extends StatelessWidget {
  const _KeyboardInsetSpace();

  @override
  Widget build(BuildContext context) => SizedBox(height: MediaQuery.viewInsetsOf(context).bottom);
}

class _SolarError extends StatelessWidget {
  const _SolarError({required this.s, required this.onRetry});
  final Strings s;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(s.solarLoadFailed, key: const ValueKey('solar-failed'), textAlign: TextAlign.center, style: const TextStyle(color: Night.muted, height: 1.5)),
            const SizedBox(height: 14),
            OutlinedButton(key: const ValueKey('solar-retry'), onPressed: onRetry, child: Text(s.retry)),
          ]),
        ),
      );
}
