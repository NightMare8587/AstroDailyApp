import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../analytics/analytics.dart';
import '../api/api_client.dart';
import '../api/models.dart';
import '../auth/google_auth.dart';
import '../auth/session.dart';
import '../auth/token_store.dart';
import '../config.dart';
import 'providers.dart';

/// The terms the person agrees to. Change this string when the privacy text changes, so everyone is asked again.
const consentVersion = '2026-11';

final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());
final googleAuthProvider = Provider<GoogleAuth>((ref) => GoogleSignInAuth());

final sessionProvider = Provider<Session>((ref) {
  return Session(
    store: ref.watch(tokenStoreProvider),
    client: http.Client(),
    baseUrl: AppConfig.apiBaseUrl,
    onSignedOut: () => ref.read(authProvider.notifier).sessionEnded(),
  );
});

enum AuthStatus { loading, signedOut, signedIn }

enum AuthProblem { none, failed, network }

class AuthState {
  const AuthState({required this.status, this.user, this.busy = false, this.problem = AuthProblem.none});
  final AuthStatus status;
  final AppUser? user;
  final bool busy;
  final AuthProblem problem;

  bool get signedIn => status == AuthStatus.signedIn && user != null;
  /// Has not filled in the setup page (name, birth date) yet. That page also records agreement to the terms.
  bool get needsSetup => signedIn && !user!.onboarded;

  /// The free answer and the paywall are all this account can open right now.
  bool get locked => signedIn && user?.onboarded == true && user?.openStart == false && user?.locked == true;

  AuthState copyWith({AuthStatus? status, AppUser? user, bool? busy, AuthProblem? problem, bool clearUser = false}) => AuthState(
        status: status ?? this.status,
        user: clearUser ? null : (user ?? this.user),
        busy: busy ?? this.busy,
        problem: problem ?? this.problem,
      );
}

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    Future.microtask(restore);
    return const AuthState(status: AuthStatus.loading);
  }

  int _accessVersion = 0; // goes up when the phone learns of a change before the server is asked again

  ApiClient get _api => ref.read(apiClientProvider);

  /// Opens the app: use the saved session if there is one, then check it with the server quietly.
  Future<void> restore() async {
    final session = ref.read(sessionProvider);
    await session.load();
    if (!session.hasTokens) {
      state = const AuthState(status: AuthStatus.signedOut);
      return;
    }
    final cached = session.cachedUser;
    if (cached != null) {
      try {
        state = AuthState(status: AuthStatus.signedIn, user: AppUser.fromJson(cached));
      } catch (_) {
        // damaged cache: fall through to asking the server
      }
    }
    final version = _accessVersion;
    try {
      var user = await _api.me();
      // An answer from before a purchase was recovered must not lock the person out again.
      final known = state.user;
      if (version != _accessVersion && known?.id == user.id) {
        user = user.withAccess(hardPaywall: known!.hardPaywall, locked: known.locked);
      }
      state = AuthState(status: AuthStatus.signedIn, user: user);
      await _adoptAccountSettings(user);
    } on ApiException catch (e) {
      if (e.status == 401) {
        await session.clear(); // the server no longer knows this session: forget it
        state = const AuthState(status: AuthStatus.signedOut);
      } else if (!state.signedIn) {
        state = const AuthState(status: AuthStatus.signedOut); // nothing cached and no way to check
      }
      // offline with a cached account: stay signed in
    }
  }

  /// Asks the server again whether a hard-paywall account is locked: a trial may have ended, or been bought elsewhere.
  Future<void> refreshAccess() async {
    if (state.user?.hardPaywall != true && state.user?.openStart != true) return;
    final version = _accessVersion;
    try {
      final user = await _api.me();
      final known = state.user;
      // An answer from before a purchase must not lock the person out right after paying.
      if (version != _accessVersion || known == null || known.id != user.id) return;
      // This runs on every resume (closing the notification panel is one): an unchanged answer must reload nothing.
      if (known.hardPaywall == user.hardPaywall && known.locked == user.locked &&
          known.openStart == user.openStart && known.earlyPaywall == user.earlyPaywall) {
        return;
      }
      state = state.copyWith(user: user);
    } catch (_) {} // offline: keep what is known
  }

  /// What the server just said about the subscription, or that the hard paywall is off ([hardPaywall] false).
  void setAccess({required bool premium, bool hardPaywall = true}) {
    final user = state.user;
    if (user == null || !user.hardPaywall) return;
    _accessVersion++;
    final locked = hardPaywall && !premium;
    if (user.hardPaywall == hardPaywall && user.locked == locked) return;
    final next = user.withAccess(hardPaywall: hardPaywall, locked: locked);
    state = state.copyWith(user: next);
    unawaited(ref.read(sessionProvider).cacheUser(next.toJson()));
  }

  Future<void> signIn() async {
    if (state.busy || state.signedIn) return; // a second tap, or a stale button, must not start another sign-in
    state = state.copyWith(busy: true, problem: AuthProblem.none);
    try {
      final token = await ref.read(googleAuthProvider).idToken();
      if (token == null) {
        state = state.copyWith(busy: false); // the person closed the picker: not an error
        return;
      }
      final user = await _api.loginWithGoogle(token);
      state = AuthState(status: AuthStatus.signedIn, user: user);
      if (user.consented) ref.read(analyticsProvider).event(AnalyticsEvent.login, {'method': 'google'}); // a new account is counted when it finishes setup
      await _adoptAccountSettings(user);
    } on ApiException catch (e) {
      state = AuthState(status: AuthStatus.signedOut, problem: e.message == 'network' ? AuthProblem.network : AuthProblem.failed);
    } catch (_) {
      state = const AuthState(status: AuthStatus.signedOut, problem: AuthProblem.failed);
    }
  }

  /// A returning person's saved language and city come from the account; a brand new account takes the phone's.
  Future<void> _adoptAccountSettings(AppUser user) async {
    if (!user.consented) return; // a brand new account takes the phone's language and city, see saveSetup
    final settings = ref.read(settingsProvider.notifier);
    if (user.language != ref.read(settingsProvider).lang) await settings.setLang(user.language, syncAccount: false);
    if (user.homePlace != null) await settings.setHomePlace(user.homePlace!, syncAccount: false);
  }

  /// Asks the server which Moon sign the birth details give (null on failure; [problem] is then set).
  Future<MoonSignCheck?> checkMoonSign({required String birthDate, String? birthTime, required Place place, String? firstName}) async {
    if (state.busy || !state.signedIn) return null;
    state = state.copyWith(busy: true, problem: AuthProblem.none);
    try {
      final check = await _api.moonSignCheck(birthDate: birthDate, birthTime: birthTime, placeId: place.id, placeApproximate: place.approximate, firstName: firstName);
      state = state.copyWith(busy: false);
      return check;
    } catch (_) {
      state = state.copyWith(busy: false, problem: AuthProblem.failed);
      return null;
    }
  }

  /// Saves the setup page. True when saved; on failure [problem] is set and the page shows it.
  /// The first save also records agreement to the terms (the person was told "By continuing you agree" on the launch
  /// screen) and gives the new account the phone's language and city. It is one request: all of it happens or none.
  Future<bool> saveSetup({
    required String firstName,
    required String lastName,
    required String dateOfBirth,
    String? gender,
    String? birthTime,
    required Place birthPlace,
    AstrologyKnown? astrologyKnown,
    int? moonSign,
    Set<String> deferredSteps = const {},
  }) async {
    if (state.busy || !state.signedIn) return false;
    state = state.copyWith(busy: true, problem: AuthProblem.none);
    try {
      final first = !state.user!.consented;
      final s = ref.read(settingsProvider);
      final user = await _api.setup(
        consentVersion: first ? consentVersion : null,
        language: first ? s.lang : null,
        homePlaceId: first ? s.homePlace?.id : null,
        firstName: firstName,
        lastName: lastName,
        dateOfBirth: dateOfBirth,
        gender: gender,
        birthTime: birthTime,
        birthPlaceId: birthPlace.id,
        birthPlaceApproximate: birthPlace.approximate,
        astrologyKnown: astrologyKnown,
        moonSign: moonSign,
      );
      state = AuthState(status: AuthStatus.signedIn, user: user);
      final analytics = ref.read(analyticsProvider);
      if (first) {
        await analytics.setCollecting(true); // they have just agreed to the terms
        analytics.event(AnalyticsEvent.signUp, {'method': 'google'});
      }
      for (final step in deferredSteps) {
        analytics.event(AnalyticsEvent.setupStep, {'step': step});
      }
      analytics.event(AnalyticsEvent.setupStep, {'step': 'done'});
      return true;
    } catch (_) {
      state = state.copyWith(busy: false, problem: AuthProblem.failed);
      return false;
    }
  }

  /// Google failing to forget the account must not keep this one signed in, with its widgets filled.
  Future<void> _googleSignOut() async {
    try {
      await ref.read(googleAuthProvider).signOut();
    } catch (_) {}
  }

  Future<void> signOut() async {
    ref.read(analyticsProvider).event(AnalyticsEvent.signOut);
    // The widgets are blanked first: the calls below can take seconds, or never return on a bad connection.
    unawaited(ref.read(widgetBridgeProvider)?.stop());
    String? pushToken;
    try {
      pushToken = await ref.read(pushServiceProvider)?.currentToken().timeout(const Duration(seconds: 3));
    } catch (_) {
      // no token, no problem: the server still ends the session
    }
    await _api.logout(pushToken: pushToken);
    await _googleSignOut();
    await ref.read(sessionProvider).clear();
    state = const AuthState(status: AuthStatus.signedOut);
  }

  /// True when the account is gone. Local sign-out follows.
  Future<bool> deleteAccount() async {
    if (state.busy || !state.signedIn) return false;
    state = state.copyWith(busy: true);
    try {
      await _api.deleteAccount();
    } catch (_) {
      state = state.copyWith(busy: false);
      return false;
    }
    ref.read(analyticsProvider).event(AnalyticsEvent.accountDeleted);
    unawaited(ref.read(widgetBridgeProvider)?.stop());
    await _googleSignOut();
    await ref.read(sessionProvider).clear();
    state = const AuthState(status: AuthStatus.signedOut);
    return true;
  }

  /// The session layer found the server no longer accepts us.
  void sessionEnded() {
    state = const AuthState(status: AuthStatus.signedOut);
  }

  /// Language and city changes made while signed in are saved to the account too (best effort).
  Future<void> pushPreferences({String? lang, int? homePlaceId, bool clearHome = false}) async {
    if (!state.signedIn || !state.user!.consented) return;
    try {
      final user = await _api.updateMe(language: lang, homePlaceId: homePlaceId, clearHomePlace: clearHome);
      state = state.copyWith(user: user);
    } catch (_) {
      // the phone's copy is already saved; the account catches up next time
    }
  }
}

final authProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

/// The signed-in person's birth profiles (empty when signed out or before consent).
final profilesProvider = FutureProvider.autoDispose<List<BirthProfile>>((ref) async {
  // Only who is signed in and what they agreed to: a change of access must not reload the profiles (and Today with them).
  final (id, consented, _) = ref.watch(authProvider.select((a) => (a.user?.id, a.user?.consented ?? false, a.user?.onboarded ?? false)));
  if (id == null || !consented) return const [];
  return ref.watch(apiClientProvider).listProfiles();
});

enum TodayMode { loading, needsSign, rashi, personal }

final todayModeProvider = Provider.autoDispose<TodayMode>((ref) {
  final auth = ref.watch(authProvider);
  final settings = ref.watch(settingsProvider);
  if (auth.status == AuthStatus.loading) return TodayMode.loading;
  if (auth.signedIn && auth.user!.consented) {
    final profiles = ref.watch(profilesProvider);
    if (profiles.isLoading) return TodayMode.loading;
    if (profiles.value?.isNotEmpty ?? false) return TodayMode.personal;
  }
  return settings.rashi == null ? TodayMode.needsSign : TodayMode.rashi;
});
