import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';

/// A card that can be picked: a tile of the grid or a row of the follow-up.
class MindCard extends StatelessWidget {
  const MindCard({super.key, required this.selected, required this.onTap, required this.child, this.padding = const EdgeInsets.all(16)});
  final bool selected;
  final VoidCallback? onTap;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? Night.surfaceRaised : Night.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: selected ? Night.violet : Night.line, width: selected ? 2 : 1),
          ),
          child: InkWell(borderRadius: BorderRadius.circular(18), onTap: onTap, child: Padding(padding: padding, child: child)),
        ),
      );
}

/// Title and small line, as on a tile or a row.
class MindWords extends StatelessWidget {
  const MindWords(this.title, this.line, {super.key, this.titleSize = 17});
  final String title;
  final String line;
  final double titleSize;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: titleSize, height: 1.3, fontWeight: FontWeight.w700, color: Night.text)),
          const SizedBox(height: 3),
          Text(line, style: TextStyle(fontSize: titleSize - 2.5, height: 1.35, color: Night.muted)),
        ],
      );
}

/// What was picked, with a way back to the six choices.
class MindChip extends StatelessWidget {
  const MindChip({super.key, required this.icon, required this.color, required this.label, required this.change, required this.onTap});
  final IconData icon;
  final Color color;
  final String label;
  final String change;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Night.surfaceRaised,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: Night.line)),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 14, 9),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
              Flexible(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: '$label  '),
                    TextSpan(text: change, style: const TextStyle(color: Night.cyan)),
                  ]),
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Night.text),
                ),
              ),
            ]),
          ),
        ),
      );
}
