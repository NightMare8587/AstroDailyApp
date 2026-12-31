import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/models.dart';
import '../../core/state/phone_country.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';

enum _Phase { idle, loading, done, error }

/// Search-as-you-type city picker. Used inline during onboarding and as a full page for "Change city".
class CityPicker extends ConsumerStatefulWidget {
  const CityPicker({super.key, required this.onPicked, this.onSkip, this.skipLabel, this.showTitle = true, this.birth = false});
  final ValueChanged<Place> onPicked;
  final VoidCallback? onSkip;
  final String? skipLabel;
  final bool showTitle;
  final bool birth; // asks where someone was born, not where they live

  @override
  ConsumerState<CityPicker> createState() => _CityPickerState();
}

class _CityPickerState extends ConsumerState<CityPicker> {
  static const debounce = Duration(milliseconds: 350);
  final _controller = TextEditingController();
  Timer? _timer;
  int _request = 0; // answers from older searches are ignored
  _Phase _phase = _Phase.idle;
  List<Place> _results = const [];
  bool _similar = false; // the results are only spelled like the text

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _changed(String text) {
    _timer?.cancel();
    final q = text.trim();
    final mine = ++_request;
    if (q.length < 2) {
      setState(() {
        _phase = _Phase.idle;
        _results = const [];
      });
      return;
    }
    _timer = Timer(debounce, () async {
      if (!mounted) return;
      setState(() => _phase = _Phase.loading);
      try {
        final found = await ref.read(apiClientProvider).searchPlaces(q, country: ref.read(searchCountryProvider));
        if (!mounted || mine != _request) return;
        setState(() {
          _results = found.places;
          _similar = found.similar;
          _phase = _Phase.done;
        });
      } catch (_) {
        if (!mounted || mine != _request) return;
        setState(() => _phase = _Phase.error);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final lang = settings.lang;
    ref.watch(searchCountryProvider); // known by the time of the first search

    Widget message(String text, {Key? key}) =>
        Padding(key: key, padding: const EdgeInsets.symmetric(vertical: 18), child: Text(text, style: const TextStyle(color: Night.muted, height: 1.5)));

    final Widget body = switch (_phase) {
      _Phase.idle => message(s.typeMore, key: const ValueKey('city-hint')),
      _Phase.loading => const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Center(child: CircularProgressIndicator())),
      _Phase.error => message(s.searchError, key: const ValueKey('city-error')),
      _Phase.done when _results.isEmpty => message(widget.birth ? s.noBirthCity : s.noCity, key: const ValueKey('city-none')),
      _Phase.done => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_similar)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 4, 2),
              child: Text(s.didYouMean, key: const ValueKey('city-similar'), style: const TextStyle(color: Night.muted, fontSize: 12.5)),
            ),
          for (final p in _results)
            InkWell(
              key: ValueKey('city-${p.id}'),
              borderRadius: BorderRadius.circular(14),
              onTap: () => widget.onPicked(p),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                child: Row(children: [
                  const Icon(Icons.place_outlined, size: 20, color: Night.violet),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.label(lang), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                      if ((lang != 'hi' || p.abroad) && p.detail() != null) Text(p.detail()!, style: const TextStyle(color: Night.muted, fontSize: 12.5)),
                    ]),
                  ),
                ]),
              ),
            ),
        ]),
    };

    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (widget.showTitle) ...[
        Text(s.chooseCity, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 24)),
        const SizedBox(height: 8),
        Text(s.cityHelp, style: const TextStyle(color: Night.muted, height: 1.5)),
        const SizedBox(height: 18),
      ],
      TextField(
        key: const ValueKey('city-search'),
        controller: _controller,
        autofocus: false,
        textInputAction: TextInputAction.search,
        onChanged: _changed,
        style: const TextStyle(fontSize: 15),
        decoration: InputDecoration(
          hintText: s.searchCity,
          hintStyle: const TextStyle(color: Night.muted),
          prefixIcon: const Icon(Icons.search_rounded, color: Night.muted),
          filled: true,
          fillColor: Night.surface,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: Night.line)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: Night.line)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: Night.violet)),
        ),
      ),
      const SizedBox(height: 8),
      body,
      if (widget.onSkip != null && widget.skipLabel != null) ...[
        const SizedBox(height: 8),
        TextButton(key: const ValueKey('city-skip'), onPressed: widget.onSkip, child: Text(widget.skipLabel!)),
      ],
    ]);
  }
}

/// The home city to show: the chosen one, else New Delhi, which the server uses. Outside India that would be wrong, so
/// there it asks for the city instead.
String homeCityLabel(WidgetRef ref) {
  final settings = ref.watch(settingsProvider);
  return settings.homePlace?.label(settings.lang) ?? (ref.watch(abroadProvider) ? settings.s.pickCityHint : settings.s.defaultCity);
}

/// Full-page version, opened from Today and from Me. Closes itself once a city is chosen.
class CityPickerPage extends ConsumerWidget {
  const CityPickerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    return StarryScaffold(
      title: Text(s.homeCity),
      body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: CityPicker(
            showTitle: false,
            onPicked: (p) async {
              await ref.read(settingsProvider.notifier).setHomePlace(p);
              if (context.mounted) Navigator.of(context).pop();
            },
            onSkip: settings.homePlace == null || ref.watch(abroadProvider) // New Delhi is no default outside India
                ? null
                : () async {
                    await ref.read(settingsProvider.notifier).useDefaultCity();
                    if (context.mounted) Navigator.of(context).pop();
                  },
            skipLabel: s.useDefaultCity,
          ),
        ),
    );
  }
}
