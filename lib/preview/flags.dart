import 'package:flutter/widgets.dart';

/// Build 26 PREVIEW only (nothing here is merged or shipped). The switch is off everywhere except the dummy app and its
/// tests, so the real screens behave as before.
bool previewBuild26 = false;

/// The preview strip above the app; pictures are taken without it.
final previewStrip = ValueNotifier(true);

/// Opens the preview paywall in place of the shipped one. Set by the dummy app.
void Function(BuildContext context, String source)? previewPaywall;
