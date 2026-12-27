import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/analytics/analytics.dart';
import '../../core/api/chat.dart';
import '../../core/api/sky.dart';
import '../../core/discovery/discovery_rules.dart';
import '../../core/discovery/discovery_service.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/providers.dart';
import '../../core/state/sky.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../ask/open_dhruv.dart';
import '../today/ask_bar.dart';
import '../today/today_style.dart';
import 'sky_art.dart';
import 'solar_entry.dart';

/// The few events worth a big card: the next full moon and new moon, the next retrograde or direct turn, and the next
/// sign change of a slow planet (or, failing that, any sign change). Soonest first.
List<SkyEvent> heroEvents(List<SkyEvent> all) {
  SkyEvent? first(bool Function(SkyEvent) test) {
    for (final e in all) {
      if (test(e)) return e;
    }
    return null;
  }

  final picks = <SkyEvent?>[
    first((e) => e.kind == 'full_moon'),
    first((e) => e.kind == 'new_moon'),
    first((e) => e.isStation),
    first((e) => e.kind == 'ingress' && const ['Jupiter', 'Saturn', 'Rahu', 'Sun'].contains(e.planet)) ??
        first((e) => e.kind == 'ingress'),
  ];
  return ([...{for (final e in picks) ?e}]..sort((a, b) => a.when.compareTo(b.when)));
}

String _kindLabel(Strings s, SkyEvent e) => switch (e.kind) {
      'ingress' => s.skyKindIngress,
      'retrograde' => s.skyKindRetrograde,
      'direct' => s.skyKindDirect,
      'new_moon' => s.skyKindNew,
      _ => s.skyKindFull,
    };

DateFormat _fmt(String pattern, String lang) {
  try {
    return DateFormat(pattern, lang == 'hi' ? 'hi' : 'en');
  } catch (_) {
    return DateFormat(pattern);
  }
}

/// Today, tomorrow, or "in 12 days", counted in calendar days on this phone.
String _when(Strings s, DateTime when) {
  final now = DateTime.now();
  final days = DateTime(when.year, when.month, when.day).difference(DateTime(now.year, now.month, now.day)).inDays;
  if (days <= 0) return s.today;
  if (days == 1) return s.tomorrow;
  return s.skyDays(days);
}

String _capRunes(String text, [int max = 600]) => String.fromCharCodes(text.runes.take(max));

AskTopic _skyOverviewTopic(SkyEvents? data, Strings s, String lang) {
  final lines = <String>[];
  for (final e in (data?.events ?? const <SkyEvent>[]).take(5)) {
    final local = e.when.toLocal();
    final date = _fmt('d MMM y', lang).format(local);
    final parts = [e.title(lang), date, if (e.house != null) s.houseArea(e.house!)];
    final candidate = [...lines, parts.join(' · ')].join('\n');
    if (lines.isNotEmpty && candidate.runes.length > 600) break;
    lines.add(parts.join(' · '));
  }
  return AskTopic(
    source: 'planet',
    label: s.skyAhead,
    note: _capRunes(lines.join('\n')),
    starters: s.askStarters('planet'),
  );
}

AskTopic _skyEventTopic(SkyEvent event, Strings s, String lang) {
  final local = event.when.toLocal();
  final date = '${_fmt('EEEE, d MMMM', lang).format(local)} · ${_fmt('h:mm a', lang).format(local)}';
  final meaning = event.meaning(lang);
  final parts = [
    event.title(lang),
    date,
    if (event.house != null) s.houseAreaN(event.house!),
    if (meaning != null && meaning.isNotEmpty) meaning,
  ];
  return AskTopic(
    source: 'planet',
    label: _capRunes(event.title(lang), 80),
    note: _capRunes(parts.join('\n')),
    starters: s.askStarters('planet'),
  );
}

/// The page behind the "sky ahead" card: what happens in the next weeks, and what each event means for you.
class SkyPage extends ConsumerStatefulWidget {
  const SkyPage({super.key});
  @override
  ConsumerState<SkyPage> createState() => _SkyPageState();
}

class _SkyPageState extends ConsumerState<SkyPage> {
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    ref.read(analyticsProvider).event(AnalyticsEvent.skyOpen);
    unawaited(ref.read(discoveryProvider.notifier).markOpened(DiscoveryFeature.sky));
  }

  bool _show(SkyEvent e) => switch (_filter) {
        'retro' => e.isStation,
        'signs' => e.kind == 'ingress',
        'moon' => e.isMoon,
        _ => true,
      };

  Future<void> _open(SkyEvent e) async {
    ref.read(analyticsProvider).event(AnalyticsEvent.skyEventOpen, {'kind': e.kind});
    final topic = await showModalBottomSheet<AskTopic>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Night.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _EventSheet(event: e),
    );
    if (mounted && topic != null) {
      openDhruvTopic(context, topic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).s;
    final lang = ref.watch(settingsProvider).lang;
    final sky = ref.watch(skyEventsProvider);

    Widget header() => Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 20, 8),
          child: Row(children: [
            IconButton(key: const ValueKey('sky-back'), icon: const Icon(Icons.arrow_back_rounded), onPressed: () => Navigator.of(context).pop()),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.skyAhead, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                Text(s.skyRange, style: const TextStyle(color: Night.muted, fontSize: 12.5, fontWeight: FontWeight.w400)),
              ]),
            ),
          ]),
        );

    Widget chips() {
      Widget chip(String id, String label) {
        final on = _filter == id;
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: GestureDetector(
            key: ValueKey('sky-filter-$id'),
            onTap: () => setState(() => _filter = id),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: BoxDecoration(
                color: on ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: on ? Colors.white : Night.line),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontWeight: on ? FontWeight.w600 : FontWeight.w500,
                  fontSize: 13.5,
                  color: on ? Night.night950 : Night.muted,
                ),
              ),
            ),
          ),
        );
      }

      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(children: [chip('all', s.skyAll), chip('retro', s.skyRetro), chip('signs', s.skySigns), chip('moon', s.skyMoon)]),
      );
    }

    Widget body(SkyEvents data) {
      final all = data.events;
      final shown = all.where(_show).toList();
      final week = DateTime.now().add(const Duration(days: 7));
      final children = <Widget>[];
      String? group;
      for (final e in shown) {
        final local = e.when.toLocal();
        final label = local.isBefore(week) ? s.skyThisWeek : _fmt('MMMM', lang).format(local);
        if (label != group) {
          group = label;
          children.add(Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 6),
            child: Text(
              label.toUpperCase(),
              style: const TextStyle(color: Night.muted, fontSize: 12, letterSpacing: 1.6, fontWeight: FontWeight.w600),
            ),
          ));
        }
        children.add(_EventRow(event: e, onTap: () => _open(e)));
      }
      final heroes = heroEvents(all);
      final heroCardWidth = math.min(268.0, math.max(220.0, MediaQuery.sizeOf(context).width - 48));
      return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        header(),
        const SolarEntry(),
        if (data.moonSign == null)
          Container(
            key: const ValueKey('sky-need-profile'),
            margin: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Night.surfaceRaised, borderRadius: BorderRadius.circular(16)),
            child: Text(s.skyNeedProfile, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w400, height: 1.45)),
          ),
        if (heroes.isNotEmpty)
          SingleChildScrollView(
            key: const ValueKey('sky-hero'),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < heroes.length; i++) ...[
                  if (i > 0) const SizedBox(width: 12),
                  SizedBox(
                    width: heroCardWidth,
                    child: _HeroCard(event: heroes[i], onTap: () => _open(heroes[i])),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 14),
        chips(),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Center(child: Text(s.skyNone, style: const TextStyle(color: Night.muted, fontWeight: FontWeight.w400))),
          )
        else
          ...children,
      ]);
    }

    return Scaffold(
      key: const ValueKey('sky-page'),
      backgroundColor: Night.night950,
      bottomNavigationBar: AskPageBar(
        hint: s.askSkyHint,
        topic: _skyOverviewTopic(sky.value, s, lang),
      ),
      body: StarryBackground(
        child: SafeArea(
          child: sky.when(
            loading: () => Column(children: [header(), const Expanded(child: Center(child: CircularProgressIndicator(key: ValueKey('sky-loading'))))]),
            error: (_, _) => Column(children: [
              header(),
              Expanded(
                child: Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 32), child: Text(s.skyLoadError, textAlign: TextAlign.center, style: const TextStyle(color: Night.muted))),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      key: const ValueKey('sky-retry'),
                      style: OutlinedButton.styleFrom(textStyle: const TextStyle(fontWeight: FontWeight.w600)),
                      onPressed: () => ref.invalidate(skyEventsProvider),
                      child: Text(s.tryAgain),
                    ),
                  ]),
                ),
              ),
            ]),
            data: body,
          ),
        ),
      ),
    );
  }
}

class _HeroCard extends ConsumerWidget {
  const _HeroCard({required this.event, required this.onTap});
  final SkyEvent event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final lang = ref.watch(settingsProvider).lang;
    final color = skyColor(event);
    final local = event.when.toLocal();
    return GestureDetector(
      key: ValueKey('sky-hero-${event.id}'),
      onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 156),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: color.withValues(alpha: .4)),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [color.withValues(alpha: .34), Night.surface, Night.night950]),
          ),
          child: Stack(children: [
            Positioned(right: -14, top: 10, child: SkyGlyph(event, size: 116)),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _fmt('EEE d MMM', lang).format(local).toUpperCase(),
                    style: const TextStyle(color: Night.muted, fontSize: 12, letterSpacing: 1.3, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 22),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 180),
                    child: Text(
                      event.title(lang),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, height: 1.2),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(_when(s, local), style: TextStyle(color: color, fontWeight: FontWeight.w500, fontSize: 13)),
                ],
              ),
            ),
          ]),
        ),
    );
  }
}

class _EventRow extends ConsumerWidget {
  const _EventRow({required this.event, required this.onTap});
  final SkyEvent event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final lang = ref.watch(settingsProvider).lang;
    final local = event.when.toLocal();
    final compact = MediaQuery.sizeOf(context).width < MediaQuery.textScalerOf(context).scale(260);
    final dayWidth = MediaQuery.textScalerOf(context).scale(42).clamp(42.0, 68.0);
    final timeText = _fmt('h:mm a', lang).format(local);
    return InkWell(
      key: ValueKey('sky-event-${event.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: dayWidth,
              child: Column(children: [
                Text('${local.day}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w500, height: 1.1)),
                Text(_fmt('EEE', lang).format(local).toUpperCase(), style: const TextStyle(color: Night.muted, fontSize: 11, fontWeight: FontWeight.w400, letterSpacing: 1)),
              ]),
            ),
            const SizedBox(width: 10),
            SkyGlyph(event, size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(event.title(lang), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(
                  [_kindLabel(s, event), if (event.house != null) s.houseArea(event.house!)].join(' · '),
                  style: TextStyle(color: skyColor(event), fontSize: 12.5, fontWeight: FontWeight.w400),
                ),
                if (compact) ...[
                  const SizedBox(height: 2),
                  Text(timeText, style: const TextStyle(color: Night.muted, fontSize: 12.5, fontWeight: FontWeight.w400)),
                ],
              ]),
            ),
            if (!compact) ...[
              const SizedBox(width: 8),
              Text(timeText, style: const TextStyle(color: Night.muted, fontSize: 13, fontWeight: FontWeight.w400)),
            ],
          ],
        ),
      ),
    );
  }
}

class _EventSheet extends ConsumerWidget {
  const _EventSheet({required this.event});
  final SkyEvent event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final lang = ref.watch(settingsProvider).lang;
    final local = event.when.toLocal();
    final meaning = event.meaning(lang);
    final dateText = '${_fmt('EEEE, d MMMM', lang).format(local)} · ${_fmt('h:mm a', lang).format(local)}';
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .85),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                key: const ValueKey('sky-detail'),
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(child: SkyGlyph(event, size: 84)),
                    const SizedBox(height: 10),
                    Text(
                      '${_kindLabel(s, event)} · ${_when(s, local)}'.toUpperCase(),
                      style: TextStyle(color: skyColor(event), fontSize: 12, letterSpacing: 1.2, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      event.title(lang),
                      key: const ValueKey('sky-detail-title'),
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1.2),
                    ),
                    if (meaning != null && meaning.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text(
                        s.skyForYou,
                        style: const TextStyle(fontSize: 13, letterSpacing: .6, color: Night.teal, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        meaning,
                        key: const ValueKey('sky-meaning'),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w400, color: Night.text, height: 1.55),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      dateText,
                      key: const ValueKey('sky-detail-date'),
                      style: const TextStyle(color: Night.muted, fontSize: 13.5, fontWeight: FontWeight.w400),
                    ),
                    if (event.house != null) ...[
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 2,
                        children: [
                          Text(
                            s.houseAreaN(event.house!),
                            style: const TextStyle(color: Night.muted, fontSize: 13, fontWeight: FontWeight.w400),
                          ),
                          Text(
                            '· ${s.skyFromMoon}',
                            style: const TextStyle(color: Night.muted, fontSize: 13, fontWeight: FontWeight.w400),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 14),
                    Text(
                      s.askDisclaimer,
                      style: const TextStyle(color: Night.muted, fontSize: 11.5, fontWeight: FontWeight.w400, height: 1.5),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1, color: Night.line),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
              child: GlowButton(
                key: const ValueKey('sky-ask-button'),
                label: s.askDhruvAboutThis,
                fontWeight: FontWeight.w600,
                onTap: () => Navigator.of(context).pop(_skyEventTopic(event, s, lang)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
