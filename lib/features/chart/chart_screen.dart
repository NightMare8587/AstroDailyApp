import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';

class ChartScreen extends ConsumerWidget {
  const ChartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    return _SoonScreen(title: s.chart, tag: s.comingSoon, body: s.chartSoon);
  }
}

class _SoonScreen extends StatelessWidget {
  const _SoonScreen({required this.title, required this.tag, required this.body});
  final String title;
  final String tag;
  final String body;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 22)),
          const SizedBox(height: 22),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: Night.line)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tag.toUpperCase(), style: const TextStyle(color: Night.violet, fontWeight: FontWeight.w800, fontSize: 11, letterSpacing: 1.2)),
              const SizedBox(height: 8),
              Text(body, style: const TextStyle(height: 1.55)),
            ]),
          ),
        ]),
      ),
    );
  }
}
