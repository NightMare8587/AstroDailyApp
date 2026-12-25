import 'package:flutter/material.dart';

import '../../core/api/models.dart';
import '../../core/theme/tokens.dart';

/// A 4 x 3 grid of the twelve Moon signs. Used for first-time setup and for changing it later.
class MoonSignPicker extends StatelessWidget {
  const MoonSignPicker({super.key, required this.title, required this.help, required this.lang, required this.onPick, this.selected});
  final String title;
  final String help;
  final String lang;
  final int? selected;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 24)),
      const SizedBox(height: 8),
      Text(help, style: const TextStyle(color: Night.muted, height: 1.5)),
      const SizedBox(height: 18),
      GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.5,
        children: [
          for (var i = 0; i < 12; i++)
            Semantics(
              button: true,
              selected: selected == i + 1,
              label: moonSigns[i].of(lang),
              child: InkWell(
                key: ValueKey('rashi-${i + 1}'),
                borderRadius: BorderRadius.circular(16),
                onTap: () => onPick(i + 1),
                child: Ink(
                  decoration: BoxDecoration(
                    color: selected == i + 1 ? null : Night.surface,
                    gradient: selected == i + 1 ? Night.glow : null,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Night.line),
                  ),
                  child: Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(moonSigns[i].of(lang), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: selected == i + 1 ? Night.night950 : Night.text)),
                      if (lang == 'hi')
                        Text(moonSigns[i].en, style: TextStyle(fontSize: 10.5, color: selected == i + 1 ? Night.night950 : Night.muted)),
                    ]),
                  ),
                ),
              ),
            ),
        ],
      ),
    ]);
  }
}
