import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import 'person_cards.dart';

/// The name, typed straight into its card.
class PersonNameCard extends StatelessWidget {
  const PersonNameCard({super.key, required this.label, required this.hint, required this.controller, required this.focus, required this.enabled, required this.onChanged});
  final String label, hint;
  final TextEditingController controller;
  final FocusNode focus;
  final bool enabled;
  final VoidCallback onChanged;

  static const _style = TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Night.text);

  @override
  Widget build(BuildContext context) => PersonCard(
        filled: controller.text.trim().isNotEmpty,
        icon: Icons.person_outline_rounded,
        onTap: enabled ? focus.requestFocus : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: Night.muted, fontSize: 12)),
          const SizedBox(height: 2),
          TextField(
            key: const ValueKey('person-name'),
            controller: controller,
            focusNode: focus,
            enabled: enabled,
            maxLength: 40,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => onChanged(),
            style: _style,
            decoration: InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.zero,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              hintText: hint,
              hintStyle: _style.copyWith(color: Night.muted),
              counterText: '',
            ),
          ),
        ]),
      );
}
