import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';

/// One field of the add-person form: an icon, the content, and a tick once it is filled.
class PersonCard extends StatelessWidget {
  const PersonCard({super.key, required this.filled, required this.icon, required this.child, this.onTap, this.tapKey});
  final bool filled;
  final IconData icon;
  final Widget child;
  final VoidCallback? onTap;
  final Key? tapKey;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: Night.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: filled ? Night.teal : Night.line, width: filled ? 1.2 : 1),
          ),
          child: InkWell(
            key: tapKey,
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(children: [
                Icon(icon, size: 20, color: filled ? Night.teal : Night.cyan),
                const SizedBox(width: 12),
                Expanded(child: child),
                const SizedBox(width: 8),
                Icon(filled ? Icons.check_rounded : Icons.chevron_right_rounded, size: 20, color: filled ? Night.teal : Night.muted),
              ]),
            ),
          ),
        ),
      );
}

/// A field that opens a picker: its label, and the value or what to do.
class PersonPickerCard extends StatelessWidget {
  const PersonPickerCard({super.key, required this.tapKey, required this.label, required this.value, required this.hint, required this.icon, required this.onTap});
  final Key tapKey;
  final String label;
  final String? value;
  final String hint;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => PersonCard(
        tapKey: tapKey,
        filled: value != null,
        icon: icon,
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: Night.muted, fontSize: 12)),
          const SizedBox(height: 2),
          Text(value ?? hint, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: value == null ? Night.muted : Night.text)),
        ]),
      );
}

/// The person's first letter in a glowing circle, the top of the form when it is not about a match.
class PersonInitial extends StatelessWidget {
  const PersonInitial({super.key, required this.name, this.size = 72});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final first = firstLetter(name);
    return Center(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: const BoxDecoration(gradient: Night.glow, shape: BoxShape.circle),
        child: first == null
            ? Icon(Icons.person_outline_rounded, color: Night.night950, size: size * .5)
            : Text(first, textScaler: TextScaler.noScaling, style: TextStyle(color: Night.night950, fontWeight: FontWeight.w800, fontSize: size * .42)),
      ),
    );
  }
}

/// The first letter as typed, upper case for plain English letters; Devanagari and emoji clusters stay whole.
String? firstLetter(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final first = trimmed.characters.first;
  final code = first.codeUnitAt(0);
  if (first.length == 1 && code >= 97 && code <= 122) return first.toUpperCase();
  return first;
}
