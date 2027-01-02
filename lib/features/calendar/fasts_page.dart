import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/fasts.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/toast.dart';
import '../me/city_picker.dart' show homeCityLabel;
import '../today/today_style.dart';
import '../today/window_clock.dart';
import 'fasts_schedule_view.dart';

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
  Timer? _clock;
  int _loadVersion = 0;

  @override
  void initState() {
    super.initState();
    _loadedPlaceId = ref.read(settingsProvider).homePlace?.id;
    _load();
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final version = ++_loadVersion;
    setState(() {
      _loading = true;
      _saving = false;
      _error = false;
    });
    try {
      final res = await ref.read(apiClientProvider).fasts();
      if (!mounted || version != _loadVersion) return;
      setState(() {
        _data = res;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || version != _loadVersion) return;
      setState(() {
        _loading = false;
        _error = true;
      });
    }
  }

  Future<void> _toggle(String kind) async {
    final current = _data;
    if (current == null || _saving) return;
    final version = _loadVersion;
    final before = List<String>.from(current.kept);
    final nextSet = before.toSet();
    if (!nextSet.add(kind)) nextSet.remove(kind);
    final next = [
      for (final k in fastOrder)
        if (nextSet.contains(k)) k,
    ];
    setState(() {
      _saving = true;
      _data = FastsSchedule(
        kept: next,
        timezone: current.timezone,
        place: current.place,
        fasts: current.fasts,
        ongoing: current.ongoing,
      );
    });
    try {
      final updated = await ref.read(apiClientProvider).setFasts(next);
      if (!mounted || version != _loadVersion) return;
      setState(() {
        _data = updated;
        _saving = false;
      });
    } catch (_) {
      if (!mounted || version != _loadVersion) return;
      setState(() {
        _saving = false;
        _data = FastsSchedule(
          kept: before,
          timezone: current.timezone,
          place: current.place,
          fasts: current.fasts,
          ongoing: current.ongoing,
        );
      });
      ref.read(toasterProvider).error(ref.read(settingsProvider).s.loadError);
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

    final now = ref.watch(nowProvider)();
    final remindersOff = ref.watch(extraTipsProvider).value == false;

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
              ? const Center(
                  child: CircularProgressIndicator(
                    key: ValueKey('fasts-loading'),
                  ),
                )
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
              : FastsScheduleView(
                  data: data,
                  now: now,
                  cityLabel: cityLabel,
                  remindersOff: remindersOff,
                  onToggle: _saving ? null : _toggle,
                  s: s,
                ),
        ),
      ),
    );
  }
}
