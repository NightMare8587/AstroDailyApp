import 'dart:math';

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
  static const purchaseStarted = 'purchase_started';
  static const purchaseCancelled = 'purchase_cancelled';
  static const paywallClosed = 'paywall_closed';
  static const lockTap = 'lock_tap';
  static const whyTap = 'why_tap';
  static const quickAskToggled = 'quick_ask_toggled';
  static const featureOpen = 'feature_open';
  static const setupStep = 'setup_step';
  static const reminderSet = 'reminder_set';
  static const offersToggled = 'offers_toggled';
  static const notificationPermission = 'notification_permission';
  static const notificationState = 'notification_state'; // allowed: yes | no, at each app opening
  static const paywallButton = 'paywall_button';
  static const playSheet = 'play_sheet';
  static const limitReached = 'limit_reached';
  static const paywallView = 'paywall_view';
  static const decisionView = 'decision_view'; // "What's on your mind?" shown
  static const decisionChoice = 'decision_choice'; // choice: marriage | single | trouble | job | money | family | studies | other | date
  static const decisionAnswer = 'decision_answer'; // choice, first (1 = just asked, 0 = opened again)
  static const decisionDatesTap = 'decision_dates_tap'; // choice: the button under the answer
  // The clip on the hard paywall, each at most once per visit; choice
  static const paywallVideoStart = 'paywall_video_start';
  static const paywallVideoEnd = 'paywall_video_end'; // the end of its first loop
  static const paywallVideoMute = 'paywall_video_mute';
  static const paywallVideoFailed = 'paywall_video_failed'; // did not load, or broke off
  static const paywallPriceFailed = 'paywall_price_failed'; // choice; no price, so nothing can be bought
  static const planSelected = 'plan_selected'; // plan: monthly | yearly
  static const purchase = 'purchase'; // plan, value in the purchase currency, currency code
  static const trialStart = 'trial_start'; // plan
  static const purchaseFailed = 'purchase_failed'; // plan
  static const soundPlay = 'sound_play'; // sound, kind: scene | track, premium
  static const soundTimer = 'sound_timer'; // minutes
  static const askMessage = 'ask_message_sent'; // nothing about the text
  static const askLimit = 'ask_limit_reached';
  static const dhruvWelcomeSeen = 'dhruv_welcome_seen';
  static const dhruvChipTap = 'dhruv_chip_tap';
  static const dhruvReplyChipTap = 'dhruv_reply_chip_tap'; // type of the message, when known; never the text
  // "Shall I ask how it went?": nothing about the event
  static const dhruvOfferShown = 'dhruv_offer_shown';
  static const dhruvOfferYes = 'dhruv_offer_yes';
  static const dhruvOfferNo = 'dhruv_offer_no';
  static const dhruvFrequencyChanged = 'dhruv_frequency_changed'; // frequency: daily | important | off
  static const dhruvMessageOpen = 'dhruv_message_open';
  static const dhruvMicTap = 'dhruv_mic_tap'; // lang
  static const dhruvMicPermission = 'dhruv_mic_permission'; // granted: 1 | 0
  static const dhruvSpeakTap = 'dhruv_speak_tap'; // action: start | stop, lang
  static const dhruvBubbleShown = 'dhruv_bubble_shown'; // feature, group
  static const dhruvBubbleDismissed = 'dhruv_bubble_dismissed'; // feature, group
  static const remindersToggled = 'reminders_toggled'; // on
  static const dailyCardsSwiped = 'daily_cards_swiped'; // the "For today" row, at most once per visit
  static const widgetOfferView = 'widget_offer_view'; // source: auto | me
  static const widgetAddRequested = 'widget_add_requested'; // widget: colour | day | planets, source
  static const widgetAddResult = 'widget_add_result'; // widget, source, result: landed | not_seen
  static const languageChanged = 'language_changed'; // lang
  static const skyOpen = 'sky_open';
  static const skyEventOpen = 'sky_event_open'; // kind
  static const solarOpen = 'solar_open'; // source: today | sky
  static const solarLockedTap = 'solar_locked_tap'; // control: date | slider | play
  static const solarLayerChange = 'solar_layer_change'; // layer: planets | stars | signs, on: 1 | 0
  static const solarWhereTap = 'solar_where_tap';
  static const solarLocationAllowed = 'solar_location_allowed';
  static const solarLocationDenied = 'solar_location_denied';
  static const pushOpen =
      'push_open'; // action: the screen the notification asked for
  static const reviewRequested = 'review_requested'; // trigger: day_liked | dhruv_reply_read | japa_done | solar_return
  static const updateOffered = 'update_offered'; // type: flexible | immediate
  static const updateAccepted = 'update_accepted'; // type
  static const updateInstalled = 'update_installed';
}

/// What the app asks of analytics and crash reporting. A fake replaces it in tests; off Android it does nothing.
abstract class Analytics {
  /// Turns collection on or off. It is off until the person has signed in and agreed to the terms.
  Future<void> setCollecting(bool on);
  void event(String name, [Map<String, Object>? params]);
  void userProperty(String name, String? value);

  /// Tells Meta ads that a free trial began: its standard StartTrial event, with the price after the trial.
  /// Call it once for each purchase, next to [AnalyticsEvent.trialStart].
  void metaTrialStarted({double? price, String? currency});
}

class NoAnalytics implements Analytics {
  @override
  Future<void> setCollecting(bool on) async {}
  @override
  void event(String name, [Map<String, Object>? params]) {}
  @override
  void userProperty(String name, String? value) {}
  @override
  void metaTrialStarted({double? price, String? currency}) {}
}

/// Also guards the fake and any pending callbacks from screens that have closed.
class ConsentAnalytics implements Analytics {
  ConsentAnalytics(this._delegate, this._agreed);

  final Analytics _delegate;
  final bool Function() _agreed;

  @override
  Future<void> setCollecting(bool on) =>
      _delegate.setCollecting(on && _agreed());

  @override
  void event(String name, [Map<String, Object>? params]) {
    if (_agreed()) _delegate.event(name, params);
  }

  @override
  void userProperty(String name, String? value) {
    if (_agreed()) _delegate.userProperty(name, value);
  }

  @override
  void metaTrialStarted({double? price, String? currency}) {
    if (_agreed()) _delegate.metaTrialStarted(price: price, currency: currency);
  }
}

class FirebaseAnalyticsService implements Analytics {
  bool? _collecting;
  Future<void> _collectionChange = Future.value();
  Future<void> _metaChange = Future.value();

  /// Meta's SDK (it counts installs and opens for Meta ads, and may read the phone's advertising ID to do it). Off in
  /// the manifest; it starts only after the person has signed in and agreed. Signing out turns its logging and the
  /// advertising ID off again.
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
  Future<void> setCollecting(bool on) {
    if (_collecting == on) return _collectionChange;
    _collecting = on;
    _metaChange = _metaChange.then((_) => _meta(on));
    return _collectionChange = _collectionChange.then((_) async {
      if (Firebase.apps.isNotEmpty) {
        try {
          await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(on);
          await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
            on,
          );
        } catch (_) {
          // Analytics must never get in the way of the app.
        }
      }
    });
  }

  void _send(Future<void> Function(FirebaseAnalytics) send) {
    if (_collecting != true) return;
    final change = _collectionChange;
    change
        .then((_) async {
          if (identical(change, _collectionChange) &&
              Firebase.apps.isNotEmpty) {
            await send(FirebaseAnalytics.instance);
          }
        })
        .catchError((_) {});
  }

  @override
  void event(String name, [Map<String, Object>? params]) =>
      _send((firebase) => firebase.logEvent(name: name, parameters: params));

  @override
  void userProperty(String name, String? value) =>
      _send((firebase) => firebase.setUserProperty(name: name, value: value));

  @override
  void metaTrialStarted({double? price, String? currency}) {
    if (_collecting != true) return;
    // After Meta's SDK has started, and not if the person signed out meanwhile.
    _metaChange = _metaChange.then((_) async {
      if (_collecting != true) return;
      try {
        await FacebookAppEvents().logStartTrial(
          price: price,
          currency: currency,
          // The package insists on an order id. A random one: Google's own would point to this person's purchase.
          orderId: List.generate(16, (_) => Random.secure().nextInt(16).toRadixString(16)).join(),
        );
      } catch (_) {
        // measuring ads must never get in the way of the app
      }
    });
  }
}
