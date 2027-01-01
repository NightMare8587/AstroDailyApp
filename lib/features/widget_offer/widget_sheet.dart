import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics.dart';
import '../../core/app_moments/app_moments.dart';
import '../../core/state/auth.dart' show authProvider, profilesProvider;
import '../../core/state/billing.dart' show isPremiumProvider;
import '../../core/state/chart.dart' show primaryProfile;
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../../core/toast.dart';
import '../../core/widget/landing_watch.dart';
import '../decision/decision_button.dart';
import '../today/today_style.dart';
import '../today/window_clock.dart' show nowProvider;
import 'home_widgets.dart';
import 'widget_not_seen.dart';

/// The sheet that offers our home-screen widgets. True when the person asked to add one; false when they said not now
/// or closed it. [source] is 'auto' (the app brought it up) or 'me'.
Future<bool> showWidgetSheet(BuildContext context, {required String source}) async {
  var asked = false;
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: Night.surface,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => AddWidgetSheet(source: source, onAsked: () => asked = true),
  );
  return asked;
}

class AddWidgetSheet extends ConsumerStatefulWidget {
  const AddWidgetSheet({super.key, required this.source, required this.onAsked});
  final String source;
  final VoidCallback onAsked;

  @override
  ConsumerState<AddWidgetSheet> createState() => _AddWidgetSheetState();
}

class _AddWidgetSheetState extends ConsumerState<AddWidgetSheet> {
  var _chosen = homeWidgets.first.id;
  bool _manual = false; // the launcher could not be asked
  bool _busy = false; // asking, or waiting to see it land
  bool _notSeen = false; // asked, and no new widget has been seen
  LandingWatch? _watch;
  late final Analytics _analytics; // kept for dispose, where ref cannot be read

  @override
  void initState() {
    super.initState();
    _analytics = ref.read(analyticsProvider)..event(AnalyticsEvent.widgetOfferView, {'source': widget.source});
  }

  @override
  void dispose() {
    _endWatch();
    super.dispose();
  }

  void _report(String chosen, String result) =>
      _analytics.event(AnalyticsEvent.widgetAddResult, {'widget': chosen, 'source': widget.source, 'result': result});

  void _endWatch() {
    final watch = _watch;
    if (watch == null) return;
    _watch = null;
    if (!watch.landed) _report(watch.widget, 'not_seen');
    watch.stop();
  }

  void _landed(String chosen) {
    _report(chosen, 'landed');
    unawaited(ref.read(momentRulesProvider).markWidgetPlaced().catchError((_) {})); // the shell settles it later
    ref.read(toasterProvider).success(ref.read(settingsProvider).s.widgetAdded, key: const ValueKey('toast-widget-added'));
    // Only this sheet, whatever may have been opened over it meanwhile.
    final route = ModalRoute.of(context)!;
    if (route.isCurrent) {
      Navigator.of(context).pop();
    } else if (route.isActive) {
      Navigator.of(context).removeRoute(route);
    }
  }

  /// The planet widget shows an empty note until its pictures exist, so they are drawn now, not on a later launch.
  Future<void> _fillPlanets() async {
    final bridge = ref.read(widgetBridgeProvider);
    if (bridge == null) return;
    final lang = ref.read(settingsProvider).lang;
    final api = ref.read(apiClientProvider);
    final today = ref.read(nowProvider)().toIso8601String().substring(0, 10);
    try {
      await bridge.updatePlanets(await api.planetCards(lang: lang), today, lang);
    } catch (_) {} // the app fills it the next time it shows today
  }

  /// The same for the "Colour and more" widget.
  Future<void> _fillColour() async {
    final bridge = ref.read(widgetBridgeProvider);
    if (bridge == null) return;
    final settings = ref.read(settingsProvider);
    final api = ref.read(apiClientProvider);
    final card = ref.read(cardProvider).value;
    final owner = card == null ? null : colourOwner(ref.read(authProvider).user?.id, card, settings);
    await bridge.updateColour(owner: owner, lang: settings.lang, fetch: () => api.dailyDays(placeId: settings.homePlace?.id));
  }

  Future<void> _add(String chosen) async {
    if (_busy) return;
    setState(() => _busy = true);
    await _watch?.check(); // the last try may have landed by now
    if (!mounted || (_watch?.landed ?? false)) return;
    _endWatch();
    widget.onAsked();
    _analytics.event(AnalyticsEvent.widgetAddRequested, {'widget': chosen, 'source': widget.source});
    // Neither the note nor the counting may stop the ask, or leave the button spinning.
    try {
      if (widget.source == 'auto') await ref.read(momentRulesProvider).markWidgetAsked();
    } catch (_) {}
    if (!mounted) return;
    final pinner = ref.read(widgetPinnerProvider);
    if (chosen == 'planets') unawaited(_fillPlanets());
    if (chosen == 'colour') unawaited(_fillColour());
    int? before;
    var absent = false; // only looked at when the phone cannot count
    try {
      before = await pinner?.count(chosen);
      if (before == null) absent = (await pinner?.placed())?.contains(chosen) == false;
    } catch (_) {}
    final asked = await pinner?.request(chosen) ?? false;
    if (!mounted) return;
    if (!asked) {
      setState(() {
        _manual = true;
        _notSeen = false;
        _busy = false;
      });
      return;
    }
    // "Asked" is all Android says: a cancel or a failure in its box is never reported.
    setState(() => _notSeen = false);
    _watch = LandingWatch(
      pinner: pinner!,
      widget: chosen,
      before: before,
      absent: absent,
      onLanded: () => _landed(chosen),
      onNotSeen: () {
        if (!_notSeen) {
          setState(() {
            _notSeen = true;
            _busy = false;
          });
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).s;
    final me = primaryProfile(ref.watch(profilesProvider).value ?? const []);
    final chart = (me?.exact ?? false) && ref.watch(isPremiumProvider) != false;
    final widgets = [for (final w in homeWidgets) if ((chart || !w.needsChart) && (me != null || !w.needsProfile)) w];
    // The one picked can leave the list while the sheet is up (Premium ran out, say).
    final chosen = widgets.any((w) => w.id == _chosen) ? _chosen : widgets.first.id;

    if (_notSeen) {
      // The previews make way, so that the steps are in sight on a small phone with large text.
      return SafeArea(
        child: WidgetNotSeen(
          s: s,
          busy: _busy,
          onRetry: () => _add(chosen),
          onSettings: () => unawaited(ref.read(widgetPinnerProvider)?.openAppSettings()),
        ),
      );
    }

    return SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
                child: Column(children: [
                  Text(s.widgetSheetTitle, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.3, color: Night.text)),
                  const SizedBox(height: 6),
                  Text(s.widgetSheetLine, textAlign: TextAlign.center, style: TodayType.body),
                ]),
              ),
              LayoutBuilder(builder: (context, box) {
                final width = widgets.length == 1 ? (box.maxWidth - 46).clamp(0.0, 300.0) : (box.maxWidth * .66).clamp(0.0, 247.0);
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: (box.maxWidth - 40).clamp(0.0, double.infinity)),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      for (final (i, w) in widgets.indexed) ...[
                        if (i > 0) const SizedBox(width: 12),
                        _Option(
                          key: ValueKey('widget-option-${w.id}'),
                          width: width,
                          name: w.name(s),
                          preview: w.previewFor(s.lang),
                          selected: w.id == chosen,
                          onTap: () => setState(() {
                            _chosen = w.id;
                            _manual = false;
                          }),
                        ),
                      ],
                    ]),
                  ),
                );
              }),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_manual)
              // In place of the button, so large text never pushes the steps out of sight.
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                child: Text(s.widgetManual, key: const ValueKey('widget-manual'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 14.5, height: 1.45, color: Night.text)),
              )
            else
              DecisionButton(key: const ValueKey('widget-add'), label: s.widgetSheetAdd, busy: _busy, onTap: () => _add(chosen)),
            TextButton(
              key: const ValueKey('widget-later'),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(_manual ? s.close : s.notNow, style: const TextStyle(color: Night.muted)),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({super.key, required this.width, required this.name, required this.preview, required this.selected, required this.onTap});
  final double width;
  final String name;
  final String preview;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: name,
        excludeSemantics: true,
        onTap: onTap,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: SizedBox(
            width: width,
            child: Column(children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: Border.all(color: selected ? Night.violet : Colors.transparent, width: 2)),
                // Both previews in one shape, so the two line up.
                child: AspectRatio(aspectRatio: 1.9, child: Image.asset(preview, fit: BoxFit.contain)),
              ),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (selected) const Padding(padding: EdgeInsets.only(right: 5), child: Icon(Icons.check_circle_rounded, size: 16, color: Night.violet)),
                Flexible(child: Text(name, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: selected ? Night.text : Night.muted))),
              ]),
            ]),
          ),
        ),
      );
}
