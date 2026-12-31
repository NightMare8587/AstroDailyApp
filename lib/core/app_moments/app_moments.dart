import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:in_app_update/in_app_update.dart' as play;
import 'package:shared_preferences/shared_preferences.dart';

import '../analytics/analytics.dart';
import '../config.dart';
import '../state/providers.dart';
import 'moment_rules.dart';

class AppReviewPlatform {
  Future<bool> isAvailable() async => false;
  Future<void> requestReview() async {}
  Future<void> openStoreListing() async {}
}

class PlayReviewPlatform extends AppReviewPlatform {
  @override
  Future<bool> isAvailable() async {
    try {
      return await InAppReview.instance.isAvailable();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> requestReview() async {
    try {
      await InAppReview.instance.requestReview();
    } catch (_) {}
  }

  @override
  Future<void> openStoreListing() async {
    try {
      await InAppReview.instance.openStoreListing();
    } catch (_) {}
  }
}

enum AppUpdateInstallStatus { unknown, pending, downloading, installing, installed, failed, canceled, downloaded }

class AppUpdateInfoData {
  const AppUpdateInfoData({
    required this.available,
    required this.flexibleAllowed,
    required this.immediateAllowed,
    required this.stalenessDays,
    required this.priority,
    required this.installStatus,
    this.inProgress = false,
  });
  final bool available;
  final bool flexibleAllowed;
  final bool immediateAllowed;
  final int? stalenessDays;
  final int priority;
  final AppUpdateInstallStatus installStatus;
  final bool inProgress; // an update the app itself started earlier has not finished
}

class AppUpdatePlatform {
  Future<AppUpdateInfoData?> checkForUpdate() async => null;
  Stream<AppUpdateInstallStatus> get installStatusStream => const Stream.empty();
  Future<bool> startFlexibleUpdate() async => false;
  Future<void> completeFlexibleUpdate() async {}
  Future<bool> performImmediateUpdate() async => false;
}

AppUpdateInstallStatus _status(play.InstallStatus s) => switch (s) {
      play.InstallStatus.unknown => AppUpdateInstallStatus.unknown,
      play.InstallStatus.pending => AppUpdateInstallStatus.pending,
      play.InstallStatus.downloading => AppUpdateInstallStatus.downloading,
      play.InstallStatus.installing => AppUpdateInstallStatus.installing,
      play.InstallStatus.installed => AppUpdateInstallStatus.installed,
      play.InstallStatus.failed => AppUpdateInstallStatus.failed,
      play.InstallStatus.canceled => AppUpdateInstallStatus.canceled,
      play.InstallStatus.downloaded => AppUpdateInstallStatus.downloaded,
    };

class PlayUpdatePlatform extends AppUpdatePlatform {
  @override
  Future<AppUpdateInfoData?> checkForUpdate() async {
    try {
      final info = await play.InAppUpdate.checkForUpdate();
      return AppUpdateInfoData(
        available: info.updateAvailability == play.UpdateAvailability.updateAvailable,
        flexibleAllowed: info.flexibleUpdateAllowed,
        immediateAllowed: info.immediateUpdateAllowed,
        stalenessDays: info.clientVersionStalenessDays,
        priority: info.updatePriority,
        installStatus: _status(info.installStatus),
        inProgress: info.updateAvailability == play.UpdateAvailability.developerTriggeredUpdateInProgress,
      );
    } catch (_) {
      return null; // sideloaded build, no Play Store, or any Play failure: stay silent
    }
  }

  @override
  Stream<AppUpdateInstallStatus> get installStatusStream {
    try {
      return play.InAppUpdate.installUpdateListener
          .map(_status)
          .handleError((Object _, StackTrace _) {});
    } catch (_) {
      return const Stream.empty();
    }
  }

  @override
  Future<bool> startFlexibleUpdate() async {
    try {
      return await play.InAppUpdate.startFlexibleUpdate() == play.AppUpdateResult.success;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> completeFlexibleUpdate() async {
    try {
      await play.InAppUpdate.completeFlexibleUpdate();
    } catch (_) {}
  }

  @override
  Future<bool> performImmediateUpdate() async {
    try {
      return await play.InAppUpdate.performImmediateUpdate() == play.AppUpdateResult.success;
    } catch (_) {
      return false;
    }
  }
}

class PrefsMomentStorage implements MomentStorage {
  PrefsMomentStorage(this._prefs);
  static const _key = 'app_moments_v1';
  final SharedPreferences _prefs;

  @override
  Future<String?> read() async => _prefs.getString(_key);

  @override
  Future<void> write(String value) async {
    await _prefs.setString(_key, value);
  }
}

final momentStorageProvider = Provider<MomentStorage>(
  (ref) => PrefsMomentStorage(ref.watch(sharedPreferencesProvider)),
);
final momentClockProvider = Provider<DateTime Function()>((_) => DateTime.now);
final momentRulesProvider = Provider<MomentRules>(
  (ref) => MomentRules(ref.watch(momentClockProvider), ref.watch(momentStorageProvider)),
);
final appReviewPlatformProvider = Provider<AppReviewPlatform>((_) => PlayReviewPlatform());
final appUpdatePlatformProvider = Provider<AppUpdatePlatform>((_) => PlayUpdatePlatform());
final appVersionProvider = Provider<String>((_) => AppConfig.appVersion);

class AppMomentsState {
  const AppMomentsState({this.updateReady = false, this.updateRequired = false});
  final bool updateReady;
  final bool updateRequired; // a hard update was backed out of or failed: the app is covered until it is done
  AppMomentsState copyWith({bool? updateReady, bool? updateRequired}) => AppMomentsState(
        updateReady: updateReady ?? this.updateReady,
        updateRequired: updateRequired ?? this.updateRequired,
      );
}

class AppMomentsController extends Notifier<AppMomentsState> {
  /// Coming back to the app asks the server again only this often, unless a hard update is already waiting.
  static const hardRecheck = Duration(minutes: 10);

  /// Play's own screen closing also "resumes" the app: that must not start the same update again at once.
  static const _justEnded = Duration(seconds: 10);

  StreamSubscription<AppUpdateInstallStatus>? _installSub;
  bool _installedLogged = false;
  String? _flexibleType; // set when the server asked for the downloading update

  Future<UpdateMode>? _mode; // the server's latest answer
  DateTime? _askedAt, _flowEndedAt;
  bool _hardBusy = false; // checking, or Play's immediate screen is up
  bool _hardDue = false; // found while a purchase was running
  bool _hardOffered = false;
  bool _resumedInPurchase = false;
  int _purchases = 0;

  /// An update or a payment has the screen: nothing else should be brought up over it.
  bool get busy => _hardBusy || _purchases > 0 || state.updateReady || state.updateRequired;

  MomentRules get _rules => ref.read(momentRulesProvider);
  AppReviewPlatform get _review => ref.read(appReviewPlatformProvider);
  AppUpdatePlatform get _update => ref.read(appUpdatePlatformProvider);

  @override
  AppMomentsState build() {
    ref.onDispose(() => _installSub?.cancel());
    Future.microtask(() async {
      try {
        await _rules.recordOpen();
      } catch (_) {}
    });
    return const AppMomentsState();
  }

  /// Called only from a good moment (liked day, 3rd+ Dhruv reply read, finished japa, returning from the solar view).
  Future<void> triggerReview(ReviewTrigger trigger, {bool blocked = false}) async {
    try {
      final version = ref.read(appVersionProvider);
      if (!await _rules.canAskReview(trigger: trigger, version: version, blocked: blocked)) return;
      if (!await _review.isAvailable()) return;
      await _rules.markReviewRequested(version: version);
      ref.read(analyticsProvider).event(AnalyticsEvent.reviewRequested, {'trigger': trigger.name});
      await _review.requestReview();
    } catch (_) {}
  }

  Future<void> openStoreListing() async {
    try {
      await _review.openStoreListing();
    } catch (_) {}
  }

  /// The build number, the part after `+` in the version. Null: the server cannot be asked.
  int? get _buildNumber {
    final parts = ref.read(appVersionProvider).split('+');
    return parts.length == 2 ? int.tryParse(parts[1]) : null;
  }

  Future<UpdateMode> _askMode() => _mode = () async {
        try {
          final build = _buildNumber;
          if (build == null || kIsWeb || defaultTargetPlatform != TargetPlatform.android) return UpdateMode.none;
          _askedAt = ref.read(momentClockProvider)();
          return await ref.read(apiClientProvider).updateMode(build);
        } catch (_) {
          return UpdateMode.none;
        }
      }();

  static bool _canForce(AppUpdateInfoData? info) => info != null && (info.available || info.inProgress) && info.immediateAllowed;

  /// Called at launch and on every resume. Acts only when the server says hard and Play can update this phone right
  /// away; in every other case the app is left open.
  Future<void> checkHardUpdate({bool resume = false}) async {
    if (_purchases > 0) {
      _resumedInPurchase = true; // the app resumes when a payment sheet closes
      return;
    }
    if (_hardBusy) return;
    final asked = _askedAt;
    if (resume && !state.updateRequired && !_hardDue && asked != null && ref.read(momentClockProvider)().difference(asked) < hardRecheck) {
      return;
    }
    _hardBusy = true;
    try {
      final mode = await _askMode();
      final info = mode == UpdateMode.hard ? await _update.checkForUpdate() : null;
      if (!_canForce(info)) {
        _clearHard();
        return;
      }
      if (_purchases > 0) {
        _hardDue = true;
        return;
      }
      _hardDue = false;
      if (!_hardOffered) {
        _hardOffered = true;
        ref.read(analyticsProvider).event(AnalyticsEvent.updateOffered, {'type': UpdateMode.hard.name});
      }
      // With the page up only its button tries again, except to resume an update that was interrupted.
      final ended = _flowEndedAt;
      if (state.updateRequired && (!info!.inProgress || (ended != null && ref.read(momentClockProvider)().difference(ended) < _justEnded))) {
        return;
      }
      await _runImmediate();
    } catch (_) {
    } finally {
      _hardBusy = false;
    }
  }

  /// The button on the covering page.
  Future<void> retryHardUpdate() async {
    if (_hardBusy || _purchases > 0) return;
    _hardBusy = true;
    try {
      if (_canForce(await _update.checkForUpdate())) {
        await _runImmediate();
      } else {
        _clearHard();
      }
    } catch (_) {
    } finally {
      _hardBusy = false;
    }
  }

  Future<void> _runImmediate() async {
    final accepted = await _update.performImmediateUpdate();
    _flowEndedAt = ref.read(momentClockProvider)();
    if (accepted) {
      ref.read(analyticsProvider).event(AnalyticsEvent.updateAccepted, {'type': UpdateMode.hard.name});
      _logInstalled(UpdateMode.hard.name);
      _clearHard();
    } else if (_purchases > 0) {
      _hardDue = true;
    } else {
      state = state.copyWith(updateRequired: true);
    }
  }

  void _clearHard() {
    _hardDue = false;
    if (state.updateRequired) state = state.copyWith(updateRequired: false);
  }

  /// From tapping Buy until the purchase is over nothing may cover the payment: a hard update waits.
  void purchaseStarted() => _purchases++;

  void purchaseEnded() {
    if (--_purchases > 0) return;
    if (!_hardDue && !_resumedInPurchase) return;
    _resumedInPurchase = false;
    unawaited(checkHardUpdate(resume: true));
  }

  /// Quiet Play update check. The caller gates this to about 30 seconds of use or a tab change, never while typing,
  /// in chat/sounds, or over another route.
  Future<void> checkForUpdate({required bool Function() canOffer}) async {
    try {
      if (!canOffer()) return;
      final mode = await (_mode ?? _askMode());
      if (!canOffer()) return;
      final info = await _update.checkForUpdate();
      if (info == null) return;
      if (mode == UpdateMode.hard && _canForce(info)) return; // [checkHardUpdate] has this one
      if (info.installStatus == AppUpdateInstallStatus.downloaded) {
        _markUpdateReady();
        return;
      }
      final offer = await _rules.decideUpdate(
        available: info.available,
        stalenessDays: info.stalenessDays,
        immediateAllowed: info.immediateAllowed,
        flexibleAllowed: info.flexibleAllowed,
        priority: info.priority,
        soft: mode == UpdateMode.soft,
      );
      if (offer == UpdateOffer.none || !canOffer()) return;
      await _rules.markUpdateOffered();
      final analytics = ref.read(analyticsProvider);
      final type = mode == UpdateMode.soft ? mode.name : offer.name;
      analytics.event(AnalyticsEvent.updateOffered, {'type': type});
      if (offer == UpdateOffer.immediate) {
        final accepted = await _update.performImmediateUpdate();
        if (accepted) {
          analytics.event(AnalyticsEvent.updateAccepted, {'type': type});
          _logInstalled();
        }
      } else {
        final accepted = await _update.startFlexibleUpdate();
        if (accepted) {
          analytics.event(AnalyticsEvent.updateAccepted, {'type': type});
          if (mode == UpdateMode.soft) _flexibleType = type;
          _listenInstall();
          // The plugin only reports success once the download has finished, so the listener above can be too late.
          _markUpdateReady();
        }
      }
    } catch (_) {}
  }

  void _listenInstall() {
    if (_installSub != null) return;
    try {
      _installSub = _update.installStatusStream.listen((status) {
        if (status == AppUpdateInstallStatus.downloaded || status == AppUpdateInstallStatus.installed) {
          _markUpdateReady();
        }
      }, onError: (Object _, StackTrace _) {});
    } catch (_) {}
  }

  void _markUpdateReady() {
    if (!state.updateReady) state = state.copyWith(updateReady: true);
  }

  void _logInstalled([String? type]) {
    if (_installedLogged) return;
    _installedLogged = true;
    ref.read(analyticsProvider).event(AnalyticsEvent.updateInstalled, type == null ? null : {'type': type});
  }

  Future<void> restartForUpdate() async {
    _logInstalled(_flexibleType); // the download alone is not an install; restarting is what installs it
    try {
      await _update.completeFlexibleUpdate();
    } catch (_) {}
  }
}

final appMomentsProvider = NotifierProvider<AppMomentsController, AppMomentsState>(AppMomentsController.new);
