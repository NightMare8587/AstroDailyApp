import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/models.dart';
import '../../core/state/auth.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../auth/birth_details_page.dart';

class ChartScreen extends ConsumerWidget {
  const ChartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final auth = ref.watch(authProvider);
    final profiles = ref.watch(profilesProvider);

    Widget card(Widget child) => Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: Night.line)),
          child: child,
        );

    final Widget body;
    if (!auth.signedIn || !auth.user!.consented) {
      body = card(Text(s.chartSignIn, key: const ValueKey('chart-sign-in'), style: const TextStyle(height: 1.55)));
    } else if (profiles.isLoading) {
      body = const Center(child: Padding(padding: EdgeInsets.only(top: 60), child: CircularProgressIndicator()));
    } else if ((profiles.value ?? const <BirthProfile>[]).isEmpty) {
      body = card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.addBirth, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 6),
        Text(s.addBirthBody, style: const TextStyle(color: Night.muted, height: 1.5)),
        const SizedBox(height: 14),
        FilledButton(
          key: const ValueKey('chart-add-birth'),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BirthDetailsPage())),
          child: Text(s.addBirth),
        ),
      ]));
    } else {
      final p = profiles.value!.first;
      body = card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.yourBirth.toUpperCase(), style: const TextStyle(color: Night.cyan, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
        const SizedBox(height: 8),
        Text(p.birthTime == null ? p.birthDate : '${p.birthDate}  ${p.birthTime}', key: const ValueKey('chart-birth'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        if (p.placeName != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(p.placeName!, style: const TextStyle(color: Night.muted))),
        const SizedBox(height: 14),
        Text(s.chartNext, style: const TextStyle(color: Night.muted, height: 1.5)),
      ]));
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.chart, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 22)),
          const SizedBox(height: 22),
          body,
        ]),
      ),
    );
  }
}
