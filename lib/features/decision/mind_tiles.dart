import 'package:flutter/material.dart';

import '../../core/i18n/strings.dart';
import 'mind_parts.dart';

typedef MindTile = ({String id, IconData icon, Color color, String title, String line});

/// The six things someone may have on their mind.
List<MindTile> mindTiles(Strings s) => [
      (id: 'love', icon: Icons.favorite_border_rounded, color: const Color(0xFFF0328C), title: s.decLove, line: s.decLoveLine),
      (id: 'job', icon: Icons.work_outline_rounded, color: const Color(0xFF2F8CFF), title: s.decJob, line: s.decJobLine),
      (id: 'money', icon: Icons.currency_rupee_rounded, color: const Color(0xFFF6B94A), title: s.decMoney, line: s.decMoneyLine),
      (id: 'family', icon: Icons.people_outline_rounded, color: const Color(0xFF2DD4BF), title: s.decFamily, line: s.decFamilyLine),
      (id: 'studies', icon: Icons.school_outlined, color: const Color(0xFF8B5CF6), title: s.decStudies, line: s.decStudiesLine),
      (id: 'other', icon: Icons.sms_outlined, color: const Color(0xFF5BD6FF), title: s.decOther, line: s.decOtherLine),
    ];

/// Two tiles in a row. On a narrow phone with very large text, one: two would break words apart.
class MindGrid extends StatelessWidget {
  const MindGrid({super.key, required this.tiles, required this.selected, required this.onTap});
  final List<MindTile> tiles;
  final String? selected;
  final ValueChanged<String>? onTap;

  static const _gap = 10.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final across = box.maxWidth / scale >= 200 ? 2 : 1;
        return Column(children: [
          for (var i = 0; i < tiles.length; i += across)
            Padding(
              padding: const EdgeInsets.only(bottom: _gap),
              child: IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var j = i; j < i + across; j++) ...[
                    if (j > i) const SizedBox(width: _gap),
                    Expanded(child: _tile(tiles[j])),
                  ],
                ]),
              ),
            ),
        ]);
      });

  Widget _tile(MindTile t) => MindCard(
        key: ValueKey('choice-${t.id}'),
        selected: t.id == selected,
        onTap: onTap == null ? null : () => onTap!(t.id),
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: t.color.withValues(alpha: .17), borderRadius: BorderRadius.circular(12)),
            child: Icon(t.icon, size: 21, color: t.color),
          ),
          const SizedBox(height: 10),
          MindWords(t.title, t.line, titleSize: 14.5),
        ]),
      );
}
