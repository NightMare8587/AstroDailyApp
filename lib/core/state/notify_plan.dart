import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth.dart';
import 'providers.dart';

/// The server's daily notification plan, as this account sees it. [level] is 'all', 'fewer', 'off', or null for
/// someone still on the older "only important" choice.
typedef NotifyPlan = ({bool on, String? level, Set<String> notifiedToday, bool saving});

/// Kept on the phone so that the weekly phone tip stays off while the plan is not loaded yet (or there is no network).
const notifyPlanOnKey = 'notify_plan_on';

/// Null when signed out or not loaded yet. While the plan is off nothing is reported to the server.
class NotifyPlanController extends Notifier<NotifyPlan?> {
  String? _user;
  int _generation = 0; // grows when the account changes
  int _version = 0; // grows with every choice made here
  final _waiting = <String>{}; // features opened before the plan was known (a notification that started the app)

  @override
  NotifyPlan? build() {
    final user = ref.watch(authProvider.select((a) => a.user?.id));
    if (_user != null && _user != user) _waiting.clear();
    _generation++;
    _user = user;
    return null;
  }

  bool _current(int generation) => ref.mounted && _generation == generation;

  /// Asked for when the app starts and comes back. [opened] reports that the app was opened.
  Future<void> refresh({bool opened = false}) async {
    if (_user == null) return;
    final generation = _generation, version = _version;
    try {
      final api = ref.read(apiClientProvider);
      final plan = await api.notifyPlan();
      if (!_current(generation)) return;
      if (version == _version) {
        state = (on: plan.on, level: plan.level, notifiedToday: plan.notifiedToday, saving: false);
        await ref.read(sharedPreferencesProvider).setBool(notifyPlanOnKey, plan.on);
      }
      if (!plan.on) {
        _waiting.clear();
        return;
      }
      final features = _waiting.toList();
      if (opened || features.isNotEmpty) {
        await api.appActivity(opened: opened, features: features);
        _waiting.removeAll(features);
      }
    } catch (_) {
      // The next visit tries again.
    }
  }

  void featureOpened(String feature) {
    final plan = state;
    if (plan == null) {
      _waiting.add(feature);
    } else if (plan.on) {
      unawaited(ref.read(apiClientProvider).appActivity(features: [feature]).catchError((_) {}));
    }
  }

  /// A notification of the plan was tapped; [opened] once the screen it names was reached.
  void tapped(int id, {required bool opened}) {
    unawaited(ref.read(apiClientProvider).pushTapped(id, opened: opened).catchError((_) {}));
  }

  /// Shows [level] at once and saves it. When that fails the earlier choice comes back, and the error is passed on.
  Future<void> setLevel(String level) async {
    final before = state;
    if (before == null || before.saving || before.level == level) return;
    final generation = _generation;
    _version++;
    state = (on: before.on, level: level, notifiedToday: before.notifiedToday, saving: true);
    try {
      await ref.read(apiClientProvider).setPushLevel(level);
    } catch (_) {
      if (_current(generation)) state = before;
      rethrow;
    }
    if (!_current(generation)) return;
    _version++;
    state = (on: before.on, level: level, notifiedToday: before.notifiedToday, saving: false);
  }
}

final notifyPlanProvider = NotifierProvider<NotifyPlanController, NotifyPlan?>(NotifyPlanController.new);
