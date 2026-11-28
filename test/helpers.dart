import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:astrodaily/app.dart';
import 'package:astrodaily/core/api/api_client.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/auth/google_auth.dart';
import 'package:astrodaily/core/auth/token_store.dart';
import 'package:astrodaily/core/state/auth.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> fixtureJson() => jsonDecode(File('test/fixtures/rashi_card.json').readAsStringSync()) as Map<String, dynamic>;

DayCard fixtureCard() => DayCard.fromJson(fixtureJson());

class Call {
  Call(this.rashi, this.lang, this.date, this.placeId);
  final int rashi;
  final String lang;
  final DateTime? date;
  final int? placeId;
}

const pune = Place(id: 1259229, name: 'Pune', nameHi: 'पुणे', state: 'Maharashtra', district: 'Pune Division');
const punaura = Place(id: 2, name: 'Punaura', state: 'Bihar', district: 'Gaya');
const delhi = Place(id: 1273294, name: 'Delhi', nameHi: 'दिल्ली', state: 'Delhi', district: 'Central Delhi');
const allPlaces = [pune, punaura, delhi];

/// Google without Google: returns a token, null (the person closed the picker), or throws.
class FakeGoogle implements GoogleAuth {
  String? token = 'google-token-1';
  bool fails = false;
  int signIns = 0;
  int signOuts = 0;

  @override
  Future<String?> idToken() async {
    signIns++;
    if (fails) throw GoogleAuthFailure('boom');
    return token;
  }

  @override
  Future<void> signOut() async => signOuts++;
}

/// An ApiClient that never touches the network.
class FakeApi extends ApiClient {
  FakeApi({this.fail = false, Map<String, dynamic>? json}) : _json = json ?? fixtureJson();
  bool fail;
  final Map<String, dynamic> _json;
  final calls = <Call>[];

  // ---- account (signed-in calls)
  AppUser? account; // what the "server" holds for the signed-in person
  AppUser loginResult = const AppUser(id: 'u1', email: 'asha@example.com', name: 'Asha Verma');
  final profiles = <BirthProfile>[];
  final log = <String>[]; // every signed-in call, in order
  bool loginFails = false;
  bool loginOffline = false;
  bool meFails401 = false;
  bool meOffline = false;
  bool deleteFails = false;
  bool updateFails = false;
  bool createFails = false;
  Map<String, Object?>? lastCreate;
  Map<String, Object?>? lastUpdate;
  Call? lastPersonalCall;

  @override
  Future<AppUser> loginWithGoogle(String idToken) async {
    log.add('login:$idToken');
    if (loginOffline) throw ApiException('network');
    if (loginFails) throw ApiException('status', status: 401);
    account = loginResult;
    return account!;
  }

  @override
  Future<AppUser> me() async {
    log.add('me');
    if (meOffline) throw ApiException('network');
    if (meFails401 || account == null) throw ApiException('signed out', status: 401);
    return account!;
  }

  @override
  Future<AppUser> updateMe({String? language, String? consentVersion, int? homePlaceId, bool clearHomePlace = false}) async {
    if (updateFails) throw ApiException('status', status: 500);
    log.add('update:${[if (language != null) 'lang=$language', if (consentVersion != null) 'consent=$consentVersion', if (homePlaceId != null) 'home=$homePlaceId', if (clearHomePlace) 'home=null'].join(',')}');
    lastUpdate = {'language': language, 'consent': consentVersion, 'home': homePlaceId, 'clear': clearHomePlace};
    final a = account!;
    final place = homePlaceId == null ? (clearHomePlace ? null : a.homePlace) : allPlaces.firstWhere((p) => p.id == homePlaceId, orElse: () => Place(id: homePlaceId, name: 'Place $homePlaceId'));
    account = AppUser(id: a.id, email: a.email, name: a.name, language: language ?? a.language, consentVersion: consentVersion ?? a.consentVersion, homePlace: place);
    return account!;
  }

  @override
  Future<List<BirthProfile>> listProfiles() async {
    log.add('profiles');
    return List.of(profiles);
  }

  @override
  Future<BirthProfile> createProfile({required String label, required String birthDate, required String birthTime, required int placeId}) async {
    log.add('create');
    lastCreate = {'label': label, 'date': birthDate, 'time': birthTime, 'place': placeId};
    if (createFails) throw ApiException('status', status: 422);
    final p = BirthProfile(id: 'p${profiles.length + 1}', label: label, birthDate: birthDate, birthTime: birthTime, placeName: 'Pune, Maharashtra');
    profiles.add(p);
    return p;
  }

  @override
  Future<DayCard> myCard({required String lang, DateTime? date, int? placeId}) async {
    log.add('myCard');
    lastPersonalCall = Call(0, lang, date, placeId);
    final j = Map<String, dynamic>.from(_json);
    j['subject'] = {'type': 'profile', 'rashi': null, 'rashi_name': null, 'profile_id': 'p1'};
    return DayCard.fromJson(j);
  }

  @override
  Future<void> logout() async => log.add('logout');

  @override
  Future<void> deleteAccount() async {
    log.add('delete');
    if (deleteFails) throw ApiException('status', status: 500);
    account = null;
    profiles.clear();
  }

  // place search
  final searches = <String>[];
  bool searchFail = false;
  final held = <String, Completer<List<Place>>>{}; // queries answered only when the test says so

  @override
  Future<List<Place>> searchPlaces(String query, {int limit = 8}) async {
    searches.add(query);
    if (held.containsKey(query)) return held[query]!.future;
    if (searchFail) throw ApiException('network');
    final q = query.toLowerCase();
    return allPlaces.where((p) => p.name.toLowerCase().startsWith(q) || (p.nameHi ?? '').startsWith(query)).toList();
  }

  @override
  Future<DayCard> rashiCard({required int rashi, required String lang, DateTime? date, int? placeId}) async {
    calls.add(Call(rashi, lang, date, placeId));
    if (fail) throw ApiException('network');
    final j = Map<String, dynamic>.from(_json);
    j['subject'] = {
      'type': 'rashi',
      'rashi': rashi,
      'rashi_name': {'en': moonSigns[rashi - 1].en, 'hi': moonSigns[rashi - 1].hi},
      'profile_id': null,
    };
    return DayCard.fromJson(j);
  }
}

class Harness {
  Harness(this.api, this.google, this.store);
  final FakeApi api;
  final FakeGoogle google;
  final MemoryTokenStore store;
}

/// A session saved on the phone from an earlier launch.
StoredSession savedSession(AppUser user) => StoredSession(
      accessToken: 'A1',
      refreshToken: 'R1',
      accessExpiresAt: DateTime.now().toUtc().add(const Duration(minutes: 10)),
      userJson: user.toJson(),
    );

Future<Harness> pumpAuthApp(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
  FakeApi? api,
  FakeGoogle? google,
  MemoryTokenStore? store,
}) async {
  await initializeDateFormatting();
  SharedPreferences.setMockInitialValues({'city_asked': true, ...prefs});
  final sp = await SharedPreferences.getInstance();
  final h = Harness(api ?? FakeApi(), google ?? FakeGoogle(), store ?? MemoryTokenStore());
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(sp),
      apiClientProvider.overrideWithValue(h.api),
      googleAuthProvider.overrideWithValue(h.google),
      tokenStoreProvider.overrideWithValue(h.store),
    ],
    child: const AstroDailyApp(),
  ));
  await tester.pumpAndSettle();
  return h;
}

/// Most tests are not about sign-in, so this starts signed out (the city question counts as answered).
Future<FakeApi> pumpApp(WidgetTester tester, {Map<String, Object> prefs = const {}, FakeApi? api}) async {
  final h = await pumpAuthApp(tester, prefs: prefs, api: api);
  return h.api;
}

/// Scrolls the control into view (the Me tab is taller than a phone screen), then taps it.
Future<void> tapKey(WidgetTester tester, Key key) async {
  await tester.ensureVisible(find.byKey(key));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}
