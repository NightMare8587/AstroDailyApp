import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/providers.dart';
import '../auth/account_section.dart';
import '../../core/theme/tokens.dart';
import 'city_picker.dart';

class MeScreen extends ConsumerWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final ctl = ref.read(settingsProvider.notifier);
    Widget langChip(String code, String label) {
      final on = settings.lang == code;
      return GestureDetector(
        key: ValueKey('lang-$code'),
        onTap: () => ctl.setLang(code),
        child: Container(
          margin: const EdgeInsets.only(right: 8),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(color: on ? Colors.white : Night.surfaceRaised, borderRadius: BorderRadius.circular(99)),
          child: Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: on ? Night.night950 : Night.text)),
        ),
      );
    }

    return SafeArea(
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
        Text(s.me, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 22)),
        const SizedBox(height: 18),
        const AccountSection(),
        const SizedBox(height: 26),
        Text(s.language, style: const TextStyle(color: Night.muted, fontSize: 12.5)),
        const SizedBox(height: 8),
        Row(children: [langChip('en', 'English'), langChip('hi', 'हिन्दी')]),
        const SizedBox(height: 28),
        Text(s.homeCity, style: const TextStyle(color: Night.muted, fontSize: 12.5)),
        const SizedBox(height: 8),
        InkWell(
          key: const ValueKey('me-city'),
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CityPickerPage())),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: Night.line)),
            child: Row(children: [
              const Icon(Icons.place_outlined, size: 20, color: Night.cyan),
              const SizedBox(width: 10),
              Expanded(child: Text(settings.homePlace?.label(settings.lang) ?? s.defaultCity, style: const TextStyle(fontWeight: FontWeight.w700))),
              Text(s.changeCity, style: const TextStyle(color: Night.violet, fontWeight: FontWeight.w700, fontSize: 13)),
            ]),
          ),
        ),
        if (ref.watch(widgetPinnerProvider) != null) ...[
          const SizedBox(height: 28),
          Text(s.homeWidget, style: const TextStyle(color: Night.muted, fontSize: 12.5)),
          const SizedBox(height: 8),
          InkWell(
            key: const ValueKey('me-add-widget'),
            borderRadius: BorderRadius.circular(16),
            onTap: () async {
              final added = await ref.read(widgetPinnerProvider)!.request();
              if (!added && context.mounted) {
                // This phone's launcher cannot be asked: say how to add it by hand.
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(key: const ValueKey('widget-manual'), content: Text(s.widgetManual), duration: const Duration(seconds: 6)));
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: Night.line)),
              child: Row(children: [
                const Icon(Icons.widgets_outlined, size: 20, color: Night.cyan),
                const SizedBox(width: 10),
                Expanded(child: Text(s.homeWidget, style: const TextStyle(fontWeight: FontWeight.w700))),
                Text(s.addWidget, style: const TextStyle(color: Night.violet, fontWeight: FontWeight.w700, fontSize: 13)),
              ]),
            ),
          ),
        ],
        const SizedBox(height: 28),
        Text(s.about, style: const TextStyle(color: Night.muted, fontSize: 12, height: 1.5)),
      ]),
    );
  }
}
