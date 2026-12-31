import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/fasts.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../../core/toast.dart';
import '../me/city_picker.dart' show homeCityLabel;
import '../today/today_style.dart';

const _fastOrder = ['ekadashi', 'pradosh', 'sankashti', 'purnima'];

/// Free Fast & Festival helper: lets the user pick which fasts they keep for evening-before
/// reminders and shows upcoming dates and home-city timings (parana, moonrise, Pradosh Kaal).
class FastsPage extends ConsumerStatefulWidget {
  const FastsPage({super.key});

  @override
  ConsumerState<FastsPage> createState() => _FastsPageState();
}

class _FastsPageState extends ConsumerState<FastsPage> {
  FastsSchedule? _data;
  bool _loading = true;
  bool _error = false;
  bool _saving = false;
  int? _loadedPlaceId;

  @override
  void initState() {
    super.initState();
    _loadedPlaceId = ref.read(settingsProvider).homePlace?.id;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final res = await ref.read(apiClientProvider).fasts();
      if (!mounted) return;
      setState(() {
        _data = res;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = true;
      });
    }
  }

  Future<void> _toggle(String kind) async {
    final current = _data;
    if (current == null || _saving) return;
    final before = List<String>.from(current.kept);
    final nextSet = before.toSet();
    if (!nextSet.add(kind)) nextSet.remove(kind);
    final next = [for (final k in _fastOrder) if (nextSet.contains(k)) k];
    setState(() {
      _saving = true;
      _data = FastsSchedule(
        kept: next,
        timezone: current.timezone,
        place: current.place,
        fasts: current.fasts,
      );
    });
    try {
      final updated = await ref.read(apiClientProvider).setFasts(next);
      if (!mounted) return;
      setState(() {
        _data = updated;
        _saving = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _data = FastsSchedule(
          kept: before,
          timezone: current.timezone,
          place: current.place,
          fasts: current.fasts,
        );
      });
      ref.read(toasterProvider).error(ref.read(settingsProvider).s.loadError);
    }
  }

  String _fmtDate(DateTime d, String lang) {
    try {
      return DateFormat('EEE, d MMM', lang == 'hi' ? 'hi' : 'en').format(d);
    } catch (_) {
      return '${d.day}/${d.month}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final lang = settings.lang;
    final currentPlaceId = settings.homePlace?.id;
    if (currentPlaceId != _loadedPlaceId) {
      _loadedPlaceId = currentPlaceId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load();
      });
    }

    final data = _data;
    final cityLabel = data?.place?.label(lang) ?? homeCityLabel(ref);

    Widget timingLine(FastDay f) {
      if (f.parana case final p?) {
        final dateStr = _fmtDate(p.date, lang);
        final timeStr = p.end == null ? s.fastsAfterSunrise(p.start) : '${p.start}–${p.end}';
        return Text('${s.fastsParana}: $dateStr · $timeStr', style: TodayType.caption.copyWith(color: Night.text));
      }
      if (f.pradoshKaal case final pk?) {
        final timeStr = pk.end == null ? pk.start : '${pk.start}–${pk.end}';
        return Text('${s.fastsPradoshKaal}: $timeStr', style: TodayType.caption.copyWith(color: Night.text));
      }
      if (f.moonrise case final mr?) {
        return Text('${s.fastsMoonrise}: $mr', style: TodayType.caption.copyWith(color: Night.text));
      }
      return const SizedBox.shrink();
    }

    final visibleFasts = data == null
        ? const <FastDay>[]
        : (data.kept.isEmpty
            ? data.fasts
            : [for (final f in data.fasts) if (data.kept.contains(f.kind)) f]);

    return StarryBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(s.fastsTitle, style: TodayType.title),
        ),
        body: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator(key: ValueKey('fasts-loading')))
              : _error || data == null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(s.loadError, key: const ValueKey('fasts-error')),
                          const SizedBox(height: 8),
                          TextButton(
                            key: const ValueKey('fasts-retry'),
                            onPressed: _load,
                            child: Text(s.retry),
                          ),
                        ],
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(Gap.m, 4, Gap.m, Gap.l),
                      children: [
                        TodayCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.fastsPickLine, style: TodayType.body.copyWith(color: Night.text)),
                              const SizedBox(height: Gap.s),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final kind in _fastOrder)
                                    FilterChip(
                                      key: ValueKey('fast-pick-$kind'),
                                      label: Text(s.fastName(kind)),
                                      selected: data.kept.contains(kind),
                                      selectedColor: Night.violet.withValues(alpha: .28),
                                      checkmarkColor: Night.text,
                                      side: const BorderSide(color: Night.line),
                                      backgroundColor: Night.surfaceRaised,
                                      onSelected: _saving ? null : (_) => _toggle(kind),
                                    ),
                                ],
                              ),
                              const SizedBox(height: Gap.s),
                              Text(
                                '${s.homeCity}: $cityLabel',
                                key: const ValueKey('fasts-city'),
                                style: TodayType.caption.copyWith(color: Night.muted),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                s.fastsReminderNote,
                                style: TodayType.caption.copyWith(color: Night.muted),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: Gap.m),
                        Text(s.fastsUpcoming, style: TodayType.label.copyWith(color: Night.muted)),
                        const SizedBox(height: Gap.s),
                        if (visibleFasts.isEmpty)
                          TodayCard(
                            child: Text(s.fastsEmpty, style: TodayType.body.copyWith(color: Night.muted)),
                          )
                        else
                          for (final f in visibleFasts)
                            Padding(
                              padding: const EdgeInsets.only(bottom: Gap.s),
                              child: TodayCard(
                                key: ValueKey('fast-card-${f.kind}-${f.date.year}-${f.date.month.toString().padLeft(2, '0')}-${f.date.day.toString().padLeft(2, '0')}'),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            f.name.of(lang),
                                            style: TodayType.title,
                                          ),
                                        ),
                                        Text(
                                          _fmtDate(f.date, lang),
                                          style: TodayType.caption.copyWith(color: Night.gold, fontWeight: FontWeight.w700),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      f.paksha == 'shukla' ? s.shukla : s.krishna,
                                      style: TodayType.caption.copyWith(color: Night.muted),
                                    ),
                                    const SizedBox(height: 6),
                                    timingLine(f),
                                  ],
                                ),
                              ),
                            ),
                        const SizedBox(height: Gap.s),
                        Text(
                          s.fastsTraditionNote,
                          key: const ValueKey('fasts-tradition-note'),
                          style: TodayType.caption.copyWith(color: Night.muted, height: 1.4),
                        ),
                      ],
                    ),
        ),
      ),
    );
  }
}
