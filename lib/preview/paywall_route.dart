import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/tokens.dart';
import 'paywall.dart';
import 'session.dart';
import 'words.dart';

/// Which message a locked tap gets: one title and one line under it.
Headline headlineFor(String source) => switch (source) {
      'ask_limit' => (title: (w) => w.headLimit, sub: (w) => w.subLimit),
      'best_time' => (title: (w) => w.headBestTime, sub: (w) => w.subBestTime),
      'muhurta' || 'calendar' || 'day' || 'calendar_day' || 'today_day' || 'week_day' || 'date_check' || 'week' => (title: (w) => w.headDates, sub: (w) => w.subDates),
      'horoscope' || 'planet_story' || 'chart_premium' || 'chart_scheme' || 'chart_profile' || 'area' || 'area_relationships' || 'area_health' || 'area_mind' =>
        (title: (w) => w.headReading, sub: (w) => w.subReading),
      'ask_voice' || 'sound_track' || 'solar' => (title: (w) => w.headExtra, sub: (w) => w.subExtra),
      _ => (title: (w) => w.headFirst, sub: (w) => w.subFirst),
    };

/// PREVIEW ONLY. The paywall with working choices and a purchase that is clearly fake.
class PreviewPaywallRoute extends ConsumerStatefulWidget {
  const PreviewPaywallRoute({super.key, required this.source});
  final String source;

  static Future<void> open(BuildContext context, String source) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PreviewPaywallRoute(source: source)));

  @override
  ConsumerState<PreviewPaywallRoute> createState() => _PreviewPaywallRouteState();
}

class _PreviewPaywallRouteState extends ConsumerState<PreviewPaywallRoute> {
  var _yearly = false;

  Future<void> _buy() async {
    final session = ref.read(previewSessionProvider);
    final w = W(session.lang);
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: Night.surfaceRaised,
        title: Text(w.fakeTitle),
        content: Text('${_yearly ? w.payYear : w.startTrial}\n\n${w.fakeBody}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(w.back)),
          FilledButton(key: const ValueKey('fake-pay'), onPressed: () => Navigator.pop(dialog, true), child: Text(w.continueWord)),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    session.buy(_yearly ? 'yearly' : 'monthly');
    refreshAccess(ref);
    Navigator.of(context).pop();
    if (session.stage != Stage.app) session.go(Stage.app);
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(previewSessionProvider);
    return PreviewPaywall(
      lang: session.lang,
      headline: headlineFor(widget.source),
      source: widget.source,
      optional: !session.trialAd,
      yearly: _yearly,
      onPlan: (yearly) => setState(() => _yearly = yearly),
      onClose: () => Navigator.of(context).pop(),
      onBuy: _buy,
    );
  }
}
