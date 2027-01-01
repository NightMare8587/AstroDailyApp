import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/analytics/analytics.dart';
import '../core/app_moments/app_moments.dart';
import '../core/auth/google_auth.dart';
import '../core/auth/token_store.dart';
import '../core/media/photo_picker.dart';
import '../core/notifications/quick_ask.dart';
import '../core/reminders/local_reminders.dart';
import '../core/state/auth.dart';
import '../core/state/phone_country.dart';
import '../core/state/providers.dart';
import '../core/voice/dhruv_voice.dart';
import '../features/sky/sky_locator.dart';
import '../features/today/window_clock.dart' show nowProvider;
import 'session.dart';
import 'words.dart';

class _NoGoogle implements GoogleAuth {
  @override
  Future<String?> idToken() async => null;
  @override
  Future<void> signOut() async {}
}

class _NoReminders implements LocalReminders {
  @override
  Future<bool> schedule({required int id, required DateTime at, required String title, String? body, String? payload, bool requestPermission = true}) async => true;
  @override
  Future<void> cancel(int id) async {}
  @override
  Future<void> refreshChannel() async {}
  @override
  Stream<String> get selectedPayloads => const Stream.empty();
  @override
  Future<String?> takeInitialPayload() async => null;
}

class _NoPhotos implements PhotoPicker {
  @override
  Future<Never?> pick(PhotoSource source) async => null;
}

class _NoLocation implements SkyLocator {
  @override
  Future<Never?> coarse() async => null;
}

/// Everything in the app that would reach the network, Google, Meta or the phone's notifications is replaced.
List<Override> previewOverrides(PreviewSession session, SharedPreferences prefs) => [
      previewSessionProvider.overrideWithValue(session),
      sharedPreferencesProvider.overrideWithValue(prefs),
      apiClientProvider.overrideWithValue(session.api),
      googleAuthProvider.overrideWithValue(_NoGoogle()),
      tokenStoreProvider.overrideWithValue(MemoryTokenStore()
        ..value = StoredSession(
            accessToken: 'preview', refreshToken: 'preview', accessExpiresAt: DateTime.now().add(const Duration(days: 365)), userJson: session.api.account!.toJson())),
      analyticsBackendProvider.overrideWithValue(NoAnalytics()),
      pushServiceProvider.overrideWithValue(null),
      widgetBridgeProvider.overrideWithValue(null),
      widgetPinnerProvider.overrideWithValue(null),
      helpDeskProvider.overrideWithValue(null),
      quickAskChannelProvider.overrideWithValue(null),
      dhruvVoiceProvider.overrideWithValue(null),
      localRemindersProvider.overrideWithValue(_NoReminders()),
      photoPickerProvider.overrideWithValue(_NoPhotos()),
      skyLocatorProvider.overrideWithValue(_NoLocation()),
      appReviewPlatformProvider.overrideWithValue(AppReviewPlatform()),
      appUpdatePlatformProvider.overrideWithValue(AppUpdatePlatform()),
      phoneCountryProvider.overrideWith((ref) async => 'IN'),
      // Nine in the morning on the first day, so the day's good times are still ahead.
      nowProvider.overrideWithValue(() => DateTime(trialStart.year, trialStart.month, trialStart.day, 9)),
    ];
