import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'theme/tokens.dart';

enum ToastKind { success, error, info }

/// One place for the short messages that say something worked, failed or needs a word. It owns the app's
/// [ScaffoldMessenger], so it can be used from any screen or controller, even after the screen that asked has gone.
class Toaster {
  /// Given to the MaterialApp as its `scaffoldMessengerKey`.
  final messengerKey = GlobalKey<ScaffoldMessengerState>();

  void success(String message, {Key? key}) => show(ToastKind.success, message, key: key);
  void error(String message, {Key? key}) => show(ToastKind.error, message, key: key);
  void info(String message, {Key? key, Duration? duration}) => show(ToastKind.info, message, key: key, duration: duration);

  /// A message that arrived while the app is open: its title and text, and a button that opens what it is about.
  void push(String title, String body, {String? openLabel, VoidCallback? onOpen}) {
    final messenger = messengerKey.currentState;
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        key: const ValueKey('toast-push'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Night.surfaceRaised,
        elevation: 0,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: Night.cyan.withValues(alpha: .5))),
        duration: const Duration(seconds: 8),
        action: onOpen == null || openLabel == null ? null : SnackBarAction(label: openLabel, textColor: Night.cyan, onPressed: onOpen),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(color: Night.text, fontSize: 14.5, fontWeight: FontWeight.w700)),
          if (body.isNotEmpty) Text(body, style: const TextStyle(color: Night.muted, fontSize: 13, height: 1.35)),
        ]),
      ));
  }

  /// Shows [message], replacing any toast already on screen (they never queue up).
  void show(ToastKind kind, String message, {Key? key, Duration? duration}) {
    final messenger = messengerKey.currentState;
    if (messenger == null) return;
    final (color, icon) = switch (kind) {
      ToastKind.success => (Night.teal, Icons.check_circle_rounded),
      ToastKind.error => (Night.rose, Icons.error_rounded),
      ToastKind.info => (Night.cyan, Icons.info_rounded),
    };
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        key: key ?? ValueKey('toast-${kind.name}'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Night.surfaceRaised,
        elevation: 0,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: color.withValues(alpha: .5))),
        duration: duration ?? (kind == ToastKind.error ? const Duration(seconds: 5) : const Duration(seconds: 3)),
        content: Row(children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(child: Text(message, style: const TextStyle(color: Night.text, fontSize: 14.5, height: 1.35))),
        ]),
      ));
  }
}

final toasterProvider = Provider<Toaster>((ref) => Toaster());
