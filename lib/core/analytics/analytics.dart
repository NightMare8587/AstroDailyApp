import 'package:facebook_app_events/facebook_app_events.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';

/// Names of the events the app records. Parameters never carry anything personal: no names, birth details,
/// chat text, emails or places.
class AnalyticsEvent {
  static const login = 'login';
  static const signUp = 'sign_up';
  static const signOut = 'sign_out';
  static const accountDeleted = 'account_deleted';
  static const tabView = 'tab_view'; // tab: today | chart | ask | sounds | me
  static const paywallView = 'paywall_view';
  static const planSelected = 'plan_selected'; // plan: monthly | yearly
  static const purchase = 'purchase'; // plan, value (rupees), currency
  static const trialStart = 'trial_start'; // plan
  static const purchaseFailed = 'purchase_failed'; // plan
  static const soundPlay = 'sound_play'; // sound, kind: scene | track, premium
  static const soundTimer = 'sound_timer'; // minutes
  static const askMessage = 'ask_message_sent'; // nothing about the text
  static const askLimit = 'ask_limit_reached';
  static const remindersToggled = 'reminders_toggled'; // on
  static const widgetAddRequested = 'widget_add_requested';
  static const languageChanged = 'language_changed'; // lang
  static const skyOpen = 'sky_open';
  static const skyEventOpen = 'sky_event_open'; // kind
  static const pushOpen = 'push_open'; // action: the screen the notification asked for
}

/// What the app asks of analytics and crash reporting. A fake replaces it in tests; off Android it does nothing.
abstract class Analytics {
  /// Turns collection on or off. It is off until the person has signed in and agreed to the terms.
  Future<void> setCollecting(bool on);
  void event(String name, [Map<String, Object>? params]);
  void userProperty(String name, String? value);
}

class NoAnalytics implements Analytics {
  @override
  Future<void> setCollecting(bool on) async {}
  @override
  void event(String name, [Map<String, Object>? params]) {}
  @override
  void userProperty(String name, String? value) {}
}

class FirebaseAnalyticsService implements Analytics {
  bool get _ready => Firebase.apps.isNotEmpty;

  /// Meta's SDK (it counts installs and opens for Meta ads). Off in the manifest; it starts only after the person has
  /// signed in and agreed, and stops when they sign out.
  Future<void> _meta(bool on) async {
    try {
      final fb = FacebookAppEvents();
      if (on) {
        await fb.initializeSdk();
        await fb.setAutoLogAppEventsEnabled(true);
        await fb.setAdvertiserIdCollectionEnabled(true);
        await fb.activateApp();
      } else {
        await fb.setAutoLogAppEventsEnabled(false);
        await fb.setAdvertiserIdCollectionEnabled(false);
      }
    } catch (_) {
      // measuring ads must never get in the way of the app
    }
  }

  @override
  Future<void> setCollecting(bool on) async {
    await _meta(on);
    if (!_ready) return;
    try {
      await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(on);
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(on);
    } catch (_) {
      // analytics must never get in the way of the app
    }
  }

  @override
  void event(String name, [Map<String, Object>? params]) {
    if (!_ready) return;
    FirebaseAnalytics.instance.logEvent(name: name, parameters: params).catchError((_) {});
  }

  @override
  void userProperty(String name, String? value) {
    if (!_ready) return;
    FirebaseAnalytics.instance.setUserProperty(name: name, value: value).catchError((_) {});
  }
}
