import 'dart:io';

import 'package:android_intent_plus/android_intent.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';

/// Where people write to us.
const supportEmail = 'support@astrodaily.co.in';

/// Opens the person's mail app with a ready message to support. Android only; tests replace it.
abstract class HelpDesk {
  /// A short description of this phone, for example "Google Pixel 8, Android 15".
  Future<String> deviceInfo();

  /// Opens the mail app with the message. False when the phone has no mail app.
  Future<bool> compose({required String subject, required String body});
}

class AndroidHelpDesk implements HelpDesk {
  @override
  Future<String> deviceInfo() async {
    try {
      final a = await DeviceInfoPlugin().androidInfo;
      return '${a.manufacturer} ${a.model}, Android ${a.version.release} (API ${a.version.sdkInt})';
    } catch (_) {
      return (!kIsWeb && Platform.isAndroid) ? 'Android' : 'unknown';
    }
  }

  @override
  Future<bool> compose({required String subject, required String body}) async {
    try {
      await AndroidIntent(
        action: 'android.intent.action.SENDTO',
        data: Uri(scheme: 'mailto', path: supportEmail).toString(),
        arguments: {'android.intent.extra.SUBJECT': subject, 'android.intent.extra.TEXT': body},
      ).launch();
      return true;
    } catch (_) {
      return false;
    }
  }
}
