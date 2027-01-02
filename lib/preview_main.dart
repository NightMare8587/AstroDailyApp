import 'package:flutter/material.dart';

import 'core/theme/theme.dart';
import 'preview/decision_screen.dart';

/// Screen previews for the owner to approve. Not part of the real app.
void main() => runApp(
  MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: const DecisionScreen()),
);
