import 'dart:async';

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
  });
  final bool available;
  final bool flexibleAllowed;
  final bool immediateAllowed;
  final int? stalenessDays;
  final int priority;
  final AppUpdateInstallStatus installStatus;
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
  const AppMomentsState({this.updateReady = false});
  final bool updateReady;
  AppMomentsState copyWith({bool? updateReady}) => AppMomentsState(updateReady: updateReady ?? this.updateReady);
}

class AppMomentsController extends Notifier<AppMomentsState> {
  StreamSubscription<AppUpdateInstallStatus>? _installSub;
  bool _installedLogged = false;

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

  /// Quiet Play update check. The caller gates this to about 30 seconds of use or a tab change, never while typing,
  /// in chat/sounds, or over another route.
  Future<void> checkForUpdate({required bool Function() canOffer}) async {
    try {
      if (!canOffer()) return;
      final info = await _update.checkForUpdate();
      if (info == null) return;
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
      );
      if (offer == UpdateOffer.none || !canOffer()) return;
      await _rules.markUpdateOffered();
      final analytics = ref.read(analyticsProvider);
      analytics.event(AnalyticsEvent.updateOffered, {'type': offer.name});
      if (offer == UpdateOffer.immediate) {
        final accepted = await _update.performImmediateUpdate();
        if (accepted) {
          analytics.event(AnalyticsEvent.updateAccepted, {'type': offer.name});
          _logInstalled();
        }
      } else {
        final accepted = await _update.startFlexibleUpdate();
        if (accepted) {
          analytics.event(AnalyticsEvent.updateAccepted, {'type': offer.name});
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

  void _logInstalled() {
    if (_installedLogged) return;
    _installedLogged = true;
    ref.read(analyticsProvider).event(AnalyticsEvent.updateInstalled);
  }

  Future<void> restartForUpdate() async {
    _logInstalled(); // the download alone is not an install; restarting is what installs it
    try {
      await _update.completeFlexibleUpdate();
    } catch (_) {}
  }
}

final appMomentsProvider = NotifierProvider<AppMomentsController, AppMomentsState>(AppMomentsController.new);
