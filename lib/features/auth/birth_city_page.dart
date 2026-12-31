import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/models.dart';
import '../../core/state/auth.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../me/city_picker.dart';
import 'moon_sign_choice_page.dart';

/// Only the city of birth, for someone who gave just the country or state when they set up. Saved into the profile
/// they already have.
class BirthCityPage extends ConsumerStatefulWidget {
  const BirthCityPage({super.key, required this.profile});
  final BirthProfile profile;
  @override
  ConsumerState<BirthCityPage> createState() => _BirthCityPageState();
}

class _BirthCityPageState extends ConsumerState<BirthCityPage> {
  bool _busy = false, _failed = false;

  Future<void> _save(Place place) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    final api = ref.read(apiClientProvider);
    final p = widget.profile;
    try {
      int? sign;
      if (!p.timeKnown) {
        // The city can move the birth date to another time zone, where the Moon may have changed sign that day.
        final check = await api.moonSignCheck(birthDate: p.birthDate, placeId: place.id);
        if (!mounted) return;
        if (check.needsChoice && !check.candidates.contains(p.moonSign)) {
          sign = await Navigator.of(context).push<int>(MaterialPageRoute(builder: (_) => MoonSignChoicePage(check: check, birthDate: p.birthDate)));
          if (!mounted) return;
          if (sign == null) {
            setState(() => _busy = false); // they went back: nothing is saved
            return;
          }
        }
      }
      await api.setBirthPlace(p.id, place.id, moonSign: sign);
      ref.invalidate(profilesProvider);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).s;
    return StarryScaffold(
      title: Text(s.addBirthCity),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (_failed) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(s.setupFailed, key: const ValueKey('city-failed'), style: const TextStyle(color: Night.rose))),
          if (_busy) const Padding(padding: EdgeInsets.only(bottom: 12), child: LinearProgressIndicator()),
          AbsorbPointer(absorbing: _busy, child: CityPicker(showTitle: false, birth: true, onPicked: _save)),
        ]),
      ),
    );
  }
}
