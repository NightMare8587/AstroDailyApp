import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import 'ask.dart' show askClockProvider;
import 'auth.dart';
import 'providers.dart';

/// Tells the server that the person has Dhruv in front of them. From the first call on, the server writes less to
/// people who never look, so an opening that is not reported would make him go quiet for someone who does read him.
///
/// At most one call a minute. An opening inside that minute is reported when it ends, because a message may have come
/// in between. A failed call is not repeated by itself: the next opening tries again.
class DhruvSeen {
  DhruvSeen(this._send, this._now);

  static const _gap = Duration(minutes: 1);

  /// One opening can be noticed twice (the app wakes up, and then hands over the tapped notification).
  static const _sameOpening = Duration(seconds: 5);

  final Future<bool> Function() _send; // false when there was nobody to report, so nothing was sent
  final DateTime Function() _now;
  DateTime? _last;
  Timer? _later;

  void opened() {
    final last = _last;
    final since = last == null ? _gap : _now().difference(last);
    if (since >= _gap || since.isNegative) {
      unawaited(_call());
    } else if (since >= _sameOpening) {
      _later ??= Timer(_gap - since, () => unawaited(_call()));
    }
  }

  Future<void> _call() async {
    dispose();
    final before = _last;
    final started = _last = _now();
    try {
      final sent = await _send();
      if (!sent && _last == started) _last = before; // the minute is not used up
    } on ApiException catch (e) {
      if (e.status == 404 || e.status == 405) return; // an older server
      if (_last == started) _last = null;
    } catch (_) {
      if (_last == started) _last = null;
    }
  }

  void dispose() {
    _later?.cancel();
    _later = null;
  }
}

final dhruvSeenProvider = Provider<DhruvSeen>((ref) {
  final user = ref.watch(authProvider.select((a) => a.user?.consented == true ? a.user?.id : null));
  final seen = DhruvSeen(() async {
    // A call that waited must not count for someone who has signed in since.
    if (user == null || !ref.mounted || ref.read(authProvider).user?.id != user) return false;
    await ref.read(apiClientProvider).dhruvSeen();
    return true;
  }, ref.read(askClockProvider));
  ref.onDispose(seen.dispose);
  return seen;
});
