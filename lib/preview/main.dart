import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'words.dart';

/// The build 26 dummy app: `flutter build apk --release -t lib/preview/main.dart` on the preview branch only.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  final prefs = await SharedPreferences.getInstance();
  final now = DateTime.now();
  trialStart = DateTime(now.year, now.month, now.day); // the dates shown are counted from the day it is tried
  try {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.astrodaily.astro_preview.sounds',
      androidNotificationChannelName: 'Sounds',
      androidNotificationIcon: 'drawable/ic_notification',
    );
  } catch (_) {}
  runApp(PreviewApp(prefs: prefs));
}
