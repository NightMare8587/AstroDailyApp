import 'package:flutter/material.dart';

import '../core/theme/tokens.dart';

class PreviewButton extends StatelessWidget {
  const PreviewButton({super.key, required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      height: 54,
      alignment: Alignment.center,
      decoration: BoxDecoration(gradient: Night.glowDeep, borderRadius: BorderRadius.circular(99)),
      child: Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
    ),
  );
}
