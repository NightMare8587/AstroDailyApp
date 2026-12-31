import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../../core/api/models.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';

final placeCountriesProvider = FutureProvider.autoDispose<List<PlaceCountry>>(retry: (_, _) => null, (ref) => ref.watch(apiClientProvider).placeCountries());

final placeStatesProvider =
    FutureProvider.autoDispose.family<List<PlaceState>, String>(retry: (_, _) => null, (ref, country) => ref.watch(apiClientProvider).placeStates(country));

/// For someone who does not know their birth place: the country and, where there are any, the state.
class UnknownPlaceFields extends ConsumerWidget {
  const UnknownPlaceFields({super.key, required this.country, required this.state, required this.enabled, required this.onChanged});
  final PlaceCountry? country;
  final PlaceState? state;
  final bool enabled;
  final void Function(PlaceCountry country, PlaceState? state) onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final lang = settings.lang;
    final country = this.country;
    // A list that is empty or did not load only hides the state: the country is enough to go on.
    final states = country == null ? null : ref.watch(placeStatesProvider(country.code)).value;

    Future<void> pickCountry() async {
      final picked = await Navigator.of(context).push<_Choice<PlaceCountry>>(MaterialPageRoute(
        builder: (_) => _ListPage<PlaceCountry>(title: s.birthCountry, items: placeCountriesProvider, reload: (ref) => ref.invalidate(placeCountriesProvider), label: (c) => c.nameIn(lang), english: (c) => c.name),
      ));
      final next = picked?.value;
      if (next != null) onChanged(next, next.code == country?.code ? state : null);
    }

    Future<void> pickState(PlaceCountry of) async {
      final items = placeStatesProvider(of.code);
      final picked = await Navigator.of(context).push<_Choice<PlaceState>>(MaterialPageRoute(
        builder: (_) => _ListPage<PlaceState>(title: s.birthState, items: items, reload: (ref) => ref.invalidate(items), label: (x) => x.nameIn(lang), english: (x) => x.name, none: s.stateUnknown),
      ));
      if (picked != null) onChanged(of, picked.value);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Box(boxKey: const ValueKey('setup-country'), label: s.birthCountry, value: country?.nameIn(lang), hint: s.chooseCountry, onTap: enabled ? pickCountry : null),
      if (country != null && (states?.isNotEmpty ?? false)) ...[
        const SizedBox(height: 11),
        _Box(boxKey: const ValueKey('setup-state'), label: s.birthState, value: state?.nameIn(lang), hint: s.chooseState, onTap: enabled ? () => pickState(country) : null),
      ],
    ]);
  }
}

/// Looks like the fields of the setup page, but opens a list.
class _Box extends StatelessWidget {
  const _Box({required this.boxKey, required this.label, required this.value, required this.hint, required this.onTap});
  final Key boxKey;
  final String label, hint;
  final String? value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Text(label.toUpperCase(), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, letterSpacing: .8, color: Night.muted)),
        ),
        Semantics(
          button: true,
          child: GestureDetector(
            key: boxKey,
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Opacity(
              opacity: onTap == null ? .45 : 1,
              child: Container(
                constraints: const BoxConstraints(minHeight: 46),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: Night.line)),
                child: Row(children: [
                  Expanded(child: Text(value ?? hint, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: value == null ? const Color(0xFF6F6C99) : Night.text))),
                  const Icon(Icons.expand_more_rounded, size: 18, color: Color(0xFF8B88B8)),
                ]),
              ),
            ),
          ),
        ),
      ]);
}

/// What was tapped in a list; a null [value] is "I don't know".
class _Choice<T> {
  const _Choice(this.value);
  final T? value;
}

class _ListPage<T> extends ConsumerStatefulWidget {
  const _ListPage({required this.title, required this.items, required this.reload, required this.label, required this.english, this.none});
  final String title;
  final ProviderListenable<AsyncValue<List<T>>> items;
  final void Function(WidgetRef ref) reload;
  final String Function(T) label;
  final String Function(T) english; // the search finds the English name in Hindi too
  final String? none;

  @override
  ConsumerState<_ListPage<T>> createState() => _ListPageState<T>();
}

class _ListPageState<T> extends ConsumerState<_ListPage<T>> {
  String _query = '';

  void _pop(T? value) {
    if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.of(context).pop(_Choice<T>(value));
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).s;
    Widget row(Key key, String text, VoidCallback onTap, {Color color = Night.text}) => InkWell(
          key: key,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Night.line))),
            child: Text(text, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: color)),
          ),
        );
    final none = widget.none;
    return StarryScaffold(
      title: Text(widget.title),
      body: ref.watch(widget.items).when(
            skipLoadingOnRefresh: false,
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: Text(s.loadError, key: const ValueKey('pick-error'), textAlign: TextAlign.center, style: const TextStyle(color: Night.muted, height: 1.5))),
                TextButton(key: const ValueKey('pick-retry'), onPressed: () => widget.reload(ref), child: Text(s.retry)),
              ]),
            ),
            data: (all) {
              final q = _query.trim().toLowerCase();
              final found = [
                for (final x in all)
                  if (widget.label(x).toLowerCase().contains(q) || widget.english(x).toLowerCase().contains(q)) x,
              ];
              return Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                  child: TextField(
                    key: const ValueKey('pick-search'),
                    onChanged: (v) => setState(() => _query = v),
                    style: const TextStyle(fontSize: 15),
                    decoration: InputDecoration(hintText: s.searchList, hintStyle: const TextStyle(color: Night.muted), prefixIcon: const Icon(Icons.search_rounded, color: Night.muted)),
                  ),
                ),
                Expanded(
                  child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
                    if (none != null && q.isEmpty) row(const ValueKey('pick-none'), none, () => _pop(null), color: Night.muted),
                    for (final x in found) row(ValueKey('pick-${widget.english(x)}'), widget.label(x), () => _pop(x)),
                    if (found.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 18), child: Text(s.nothingFound, key: const ValueKey('pick-empty'), style: const TextStyle(color: Night.muted))),
                  ]),
                ),
              ]);
            },
          ),
    );
  }
}
