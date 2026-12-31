import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';

/// The pinned bottom of the add-person form: the error, a privacy line and the button.
class PersonSaveBar extends StatelessWidget {
  const PersonSaveBar({super.key, required this.label, required this.privacy, required this.ready, required this.saving, required this.onSave, this.error});
  final String label, privacy;
  final String? error;
  final bool ready, saving;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(error!, key: const ValueKey('birth-error'), textAlign: TextAlign.center, style: const TextStyle(color: Night.rose)),
            ),
          Text(privacy, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: Night.muted, height: 1.3)),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(99),
              clipBehavior: Clip.antiAlias,
              child: Ink(
                decoration: BoxDecoration(
                  gradient: ready ? Night.glowDeep : null,
                  color: ready ? null : Night.surfaceRaised,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: InkWell(
                  key: const ValueKey('birth-save'),
                  onTap: saving ? null : onSave,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
                    child: Center(
                      child: saving
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: ready ? Colors.white : Night.muted)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ]),
      );
}
