import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics.dart';
import '../api/followups.dart';
import 'auth.dart';
import 'providers.dart';

typedef FrequencySetting = ({DhruvFrequency value, bool saving});

/// How often Dhruv may start a chat. Null when signed out, not loaded yet, or when the server does not know this
/// setting. Another account starts from null again: it never sees or uses the choice of the one before.
class DhruvFrequencyController extends Notifier<FrequencySetting?> {
  String? _user;
  int _generation = 0; // grows when the account changes
  int _version = 0; // grows with every choice made here, so an answer asked for before it is not used

  @override
  FrequencySetting? build() {
    _generation++;
    _user = ref.watch(authProvider.select((a) => a.user?.id));
    return null;
  }

  bool _current(int generation) => ref.mounted && _generation == generation;

  /// Asked for each time Me comes into view, so a load that failed is tried again. A failure keeps what is there.
  Future<void> refresh() async {
    if (_user == null) return;
    final generation = _generation, version = _version;
    try {
      final value = await ref.read(apiClientProvider).dhruvFrequency();
      if (!_current(generation) || version != _version) return;
      state = value == null ? null : (value: value, saving: false);
    } catch (_) {
      // The next visit tries again.
    }
  }

  /// Shows [value] at once and saves it. When that fails the earlier choice comes back, and the error is passed on.
  Future<void> set(DhruvFrequency value) async {
    final before = state;
    if (before == null || before.saving || before.value == value) return;
    final generation = _generation;
    _version++;
    state = (value: value, saving: true);
    try {
      await ref.read(apiClientProvider).setDhruvFrequency(value);
    } catch (_) {
      if (!_current(generation)) return;
      _version++;
      state = before;
      rethrow;
    }
    if (!_current(generation)) return;
    _version++; // an answer asked for while this was being saved may still hold the old choice
    state = (value: value, saving: false);
    ref.read(analyticsProvider).event(AnalyticsEvent.dhruvFrequencyChanged, {'frequency': value.name});
  }
}

final dhruvFrequencyProvider = NotifierProvider<DhruvFrequencyController, FrequencySetting?>(DhruvFrequencyController.new);
