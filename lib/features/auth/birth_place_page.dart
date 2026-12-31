import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../me/city_picker.dart';

/// The city search again, but it returns the place instead of saving it as the home city.
class BirthPlacePage extends ConsumerWidget {
  const BirthPlacePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    return StarryScaffold(
      title: Text(s.birthPlace),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: CityPicker(showTitle: false, birth: true, onPicked: (p) => Navigator.of(context).pop(p)),
      ),
    );
  }
}
