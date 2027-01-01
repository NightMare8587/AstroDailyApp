import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../api/decision.dart';
import 'auth.dart';
import 'providers.dart';

/// The free answer of a hard-paywall account. Read again when the account locks or unlocks, because the dates come
/// and go with it.
class DecisionController extends AsyncNotifier<Decision> {
  static const _none = Decision(locked: false, available: false);

  @override
  Future<Decision> build() async {
    final (id, decisionEnabled, _) = ref.watch(authProvider.select((a) =>
      (a.user?.id, a.user?.hardPaywall == true || a.user?.openStart == true, a.locked)));
    if (id == null || !decisionEnabled) return _none;
    return _guard(() => ref.read(apiClientProvider).decision());
  }

  /// Throws if the server could not answer.
  Future<void> ask({required String choice, String? partnerProfileId, DateTime? date, String? task, String? topic}) async {
    final api = ref.read(apiClientProvider);
    state = AsyncData(await _guard(() => api.askDecision(choice: choice, partnerProfileId: partnerProfileId, date: date, task: task, topic: topic)));
  }

  Future<Decision> _guard(Future<Decision> Function() call) async {
    try {
      return await call();
    } on ApiException catch (e) {
      if (e.status != 404) rethrow;
      // The hard paywall was switched off, or does not apply here any more: open the app.
      ref.read(authProvider.notifier).setAccess(premium: false, hardPaywall: false);
      return _none;
    }
  }
}

final decisionProvider = AsyncNotifierProvider<DecisionController, Decision>(DecisionController.new, retry: (_, _) => null);

/// Set by a purchase made behind the hard paywall: the person sees the dates they paid for before the rest of the app.
class ShowDates extends Notifier<bool> {
  @override
  bool build() => false;
  void set(bool v) => state = v;
}

final showDatesProvider = NotifierProvider<ShowDates, bool>(ShowDates.new);
