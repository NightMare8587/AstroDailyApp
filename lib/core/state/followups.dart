import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics.dart';
import '../api/api_client.dart';
import '../api/followups.dart';
import 'auth.dart';
import 'providers.dart';

/// Why a Yes or No did not go through: ten events are kept already, or it can simply be tried again.
enum FollowupProblem { full, failed }

class FollowupsState {
  const FollowupsState({
    this.items = const [],
    this.loaded = false,
    this.loadFailed = false,
    this.busy,
    this.chatOfferId,
    this.problem,
  });

  final List<DhruvFollowup> items; // soonest first
  final bool loaded, loadFailed;
  final String? busy; // the id being answered or removed; one at a time
  final String? chatOfferId; // the one offer the chat shows
  final ({String id, FollowupProblem kind})? problem;

  Iterable<DhruvFollowup> get offers => items.where((f) => !f.accepted);
  Iterable<DhruvFollowup> get kept => items.where((f) => f.accepted);
  DhruvFollowup? get chatOffer => offers.where((f) => f.id == chatOfferId).firstOrNull;

  /// Whether there is anything to open the list for. An older server, or one with this switched off, has nothing.
  bool get hasAny => items.isNotEmpty;

  FollowupProblem? problemOf(String id) => problem?.id == id ? problem?.kind : null;
}

/// The events Dhruv follows, and his offers to ask about one.
class FollowupsController extends Notifier<FollowupsState> {
  String? _user;
  int _generation = 0; // grows when the account changes
  int _version = 0; // grows with every change made here, so a list asked for before it is not used
  Future<void>? _refreshing;
  final _shown = <String>{};

  @override
  FollowupsState build() {
    _generation++;
    _refreshing = null;
    _shown.clear();
    _user = ref.watch(authProvider.select((a) => a.user?.consented == true ? a.user?.id : null));
    return const FollowupsState();
  }

  ApiClient get _api => ref.read(apiClientProvider);
  bool _current(int generation) => ref.mounted && _generation == generation;

  Future<void> refresh() {
    if (_user == null) return Future.value();
    final running = _refreshing;
    if (running != null) return running;
    late final Future<void> load;
    load = _load().whenComplete(() {
      if (identical(_refreshing, load)) _refreshing = null;
    });
    return _refreshing = load;
  }

  Future<void> _load() async {
    final generation = _generation;
    while (true) {
      final version = _version;
      List<DhruvFollowup>? items;
      try {
        items = await _api.followups();
      } on ApiException catch (e) {
        if (e.status == 404 || e.status == 405) items = const []; // an older server
      } catch (_) {
        // Handled below: what is on screen stays.
      }
      if (!_current(generation)) return;
      if (items == null) {
        _set(loadFailed: true);
        return;
      }
      if (version != _version) continue;
      final offers = items.where((f) => !f.accepted);
      final current = state.chatOfferId;
      final keep = offers.any((f) => f.id == current);
      _set(items: items, loaded: true, loadFailed: false, chatOfferId: () => keep ? current : offers.firstOrNull?.id);
      return;
    }
  }

  /// An offer that came with a reply. The chat shows it before any older one.
  void offered(DhruvFollowup offer) {
    _version++;
    final items = [...state.items.where((f) => f.id != offer.id), offer]..sort((a, b) => a.date.compareTo(b.date));
    _set(items: items, chatOfferId: () => offer.id, problem: () => null);
  }

  /// The offer is on screen in the chat. Counted once.
  void shown(String id) {
    if (_shown.add(id)) ref.read(analyticsProvider).event(AnalyticsEvent.dhruvOfferShown);
  }

  /// Yes. True when it was saved; an offer that is gone by now is just removed.
  Future<bool> accept(String id) => _answer(
    id,
    () => _api.acceptFollowup(id),
    event: AnalyticsEvent.dhruvOfferYes,
    change: (f) => f.accept(),
  );

  /// No.
  Future<bool> decline(String id) => _answer(id, () => _api.deleteFollowup(id), event: AnalyticsEvent.dhruvOfferNo, goneIsDone: true);

  /// Not any more, for an event that was accepted.
  Future<bool> remove(String id) => _answer(id, () => _api.deleteFollowup(id), goneIsDone: true);

  Future<bool> _answer(
    String id,
    Future<void> Function() send, {
    String? event,
    DhruvFollowup Function(DhruvFollowup)? change,
    bool goneIsDone = false,
  }) async {
    if (state.busy != null || _user == null) return false;
    final generation = _generation;
    _set(busy: () => id, problem: () => null);
    var done = true, gone = false;
    try {
      await send();
    } on ApiException catch (e) {
      if (!_current(generation)) return false;
      gone = e.status == 404;
      done = gone && goneIsDone;
      if (!gone) {
        _set(busy: () => null, problem: () => (id: id, kind: e.status == 409 ? FollowupProblem.full : FollowupProblem.failed));
        return false;
      }
    } catch (_) {
      if (_current(generation)) _set(busy: () => null, problem: () => (id: id, kind: FollowupProblem.failed));
      return false;
    }
    if (!_current(generation)) return false;
    _version++;
    // Another open offer waits for the next visit: it must not slide under a finger that is still tapping.
    final answeredInChat = state.chatOfferId == id;
    _set(
      busy: () => null,
      items: [
        for (final f in state.items)
          if (f.id != id) f else if (!gone && change != null) change(f),
      ],
      chatOfferId: answeredInChat ? () => null : null,
    );
    if (done && event != null) ref.read(analyticsProvider).event(event);
    return done;
  }

  void _set({
    List<DhruvFollowup>? items,
    bool? loaded,
    bool? loadFailed,
    String? Function()? busy,
    String? Function()? chatOfferId,
    ({String id, FollowupProblem kind})? Function()? problem,
  }) {
    state = FollowupsState(
      items: items ?? state.items,
      loaded: loaded ?? state.loaded,
      loadFailed: loadFailed ?? state.loadFailed,
      busy: busy == null ? state.busy : busy(),
      chatOfferId: chatOfferId == null ? state.chatOfferId : chatOfferId(),
      problem: problem == null ? state.problem : problem(),
    );
  }
}

final followupsProvider = NotifierProvider<FollowupsController, FollowupsState>(FollowupsController.new);
