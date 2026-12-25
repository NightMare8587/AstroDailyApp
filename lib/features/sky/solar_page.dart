import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics.dart';
import '../../core/app_moments/app_moments.dart';
import '../../core/app_moments/moment_rules.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/billing.dart';
import '../../core/state/providers.dart';
import '../../core/state/sky.dart';
import '../../core/theme/tokens.dart';
import '../ask/open_dhruv.dart';
import '../premium/paywall_page.dart';
import 'solar_model.dart';
import 'solar_web.dart';

/// The 3D solar system page shown inside the app.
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
  bool _paused = false;
  DateTime? _enteredAt;
  bool _returned = false;

  @override
  void initState() {
    super.initState();
    _enteredAt = ref.read(momentClockProvider)();
    WidgetsBinding.instance.addObserver(this);
    ref.read(analyticsProvider).event(AnalyticsEvent.solarOpen, {'source': widget.source});
    _web = ref.read(solarWebFactoryProvider)(SolarWebCallbacks(onMessage: _onMessage, onFailed: _onFailed));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _web.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      if (_paused) return;
      _paused = true;
      unawaited(_web.pause());
    } else if (state == AppLifecycleState.resumed && _paused) {
      _paused = false;
      unawaited(_web.resume());
    }
  }

  void _onMessage(String raw) {
    if (!mounted) return;
    switch (parseSolarMessage(raw)) {
      case SolarReady():
        if (!_ready) setState(() => _ready = true);
      case SolarFailed():
        _failed = true;
        _ready = false;
        setState(() {});
      case SolarPremium(:final control):
        _onPremium(control);
      case SolarAsk(:final body, :final date):
        final topic = solarAskTopic(body: body, date: date, s: ref.read(settingsProvider).s);
        if (topic != null) openDhruvTopic(context, topic);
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
    setState(() {
      _failed = false;
      _ready = false;
    });
    unawaited(_web.reload());
    final config = _config;
    if (config != null) unawaited(_web.configure(config));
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
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _onReturned();
      },
      child: Scaffold(
        key: const ValueKey('solar-page'),
        backgroundColor: Night.night950,
        appBar: AppBar(
          backgroundColor: Night.night950,
          elevation: 0,
          title: Text(s.solarTitle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        ),
        body: _failed
            ? _SolarError(s: s, onRetry: _retry)
            : Stack(
                children: [
                  Positioned.fill(child: _web.build(context)),
                  if (!_ready)
                    const Positioned.fill(
                      child: ColoredBox(
                        color: Night.night950,
                        child: Center(child: CircularProgressIndicator(key: ValueKey('solar-loading'))),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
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
