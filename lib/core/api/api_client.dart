import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../app_moments/moment_rules.dart';
import '../auth/session.dart';
import '../config.dart';
import '../billing/store.dart';
import 'billing.dart';
import 'calendar.dart';
import 'kundli.dart';
import 'chat.dart';
import 'daily_cards.dart';
import 'fasts.dart';
import 'followups.dart';
import 'inbox.dart';
import 'love.dart';
import 'match.dart';
import 'decision.dart';
import 'models.dart';
import 'muhurta.dart';
import 'planet_cards.dart';
import 'sky.dart';
import 'sounds.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.status, this.reason, this.premium, this.retryAfterSeconds, this.limitKind});
  final String message;
  final int? status, retryAfterSeconds;
  final String? reason, limitKind;
  final bool? premium;
  @override
  String toString() => 'ApiException($status): $message';
}

/// The only place that knows URLs. Screens depend on this type so tests can swap in a fake.
/// The written horoscope for a day. A free account gets only its opening, marked [locked].
class DailyText {
  const DailyText(this.text, {this.locked = false});
  final String text;
  final bool locked;
}

class ApiClient {
  ApiClient({http.Client? client, String? baseUrl, this.session, Future<void> Function(Duration)? wait})
      : _http = client ?? http.Client(),
        _base = baseUrl ?? AppConfig.apiBaseUrl,
        _wait = wait ?? Future<void>.delayed;

  final http.Client _http;
  final String _base;
  final Future<void> Function(Duration) _wait; // tests pass one that returns at once

  /// Present in the real app; the signed-in calls below need it.
  final Session? session;

  Future<DayCard> rashiCard({required int rashi, required String lang, DateTime? date, int? placeId}) async {
    final q = <String, String>{'lang': lang};
    if (placeId != null) q['place_id'] = '$placeId';
    if (date != null) {
      final m = date.month.toString().padLeft(2, '0');
      final d = date.day.toString().padLeft(2, '0');
      q['date'] = '${date.year}-$m-$d';
    }
    final json = await _getJson(Uri.parse('$_base/v1/horoscope/rashi/$rashi').replace(queryParameters: q));
    try {
      return DayCard.fromJson(json);
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// Whether this Android [build] should update itself. Works signed out. Any failure or unknown answer is
  /// [UpdateMode.none], so an unreachable server never keeps anyone out.
  Future<UpdateMode> updateMode(int build) async {
    try {
      final uri = Uri.parse('$_base/v1/app/update').replace(queryParameters: {'platform': 'android', 'build': '$build'});
      final r = await _http.get(uri).timeout(const Duration(seconds: 5));
      if (r.statusCode != 200) return UpdateMode.none;
      final mode = (jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>)['mode'];
      return UpdateMode.values.asNameMap()[mode] ?? UpdateMode.none;
    } catch (_) {
      return UpdateMode.none;
    }
  }

  /// Place search for the home-city picker. Needs at least two characters (the server enforces it too).
  /// [country] (two letters) searches the whole world, that country's places first; without it only India.
  Future<PlaceMatches> searchPlaces(String query, {int limit = 8, String? country}) async {
    final json = await _getJson(
      Uri.parse('$_base/v1/places/search').replace(queryParameters: {'q': query, 'limit': '$limit', 'country': ?country}),
    );
    try {
      return (
        places: (json['results'] as List).map((e) => Place.fromJson(e as Map<String, dynamic>)).toList(),
        similar: json['similar'] == true, // older servers do not send it
      );
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// The countries someone who does not know their birth place can choose from.
  Future<List<PlaceCountry>> placeCountries() async {
    final json = await _getJson(Uri.parse('$_base/v1/places/countries'));
    try {
      return [for (final c in json['results'] as List) PlaceCountry.fromJson(c as Map<String, dynamic>)];
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// The states of a [country] (two letters). Empty when it has none.
  Future<List<PlaceState>> placeStates(String country) async {
    final json = await _getJson(Uri.parse('$_base/v1/places/states').replace(queryParameters: {'country': country}));
    try {
      return [for (final x in json['results'] as List) PlaceState.fromJson(x as Map<String, dynamic>)];
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    final http.Response r;
    try {
      r = await _http.get(uri).timeout(const Duration(seconds: 20));
    } catch (_) {
      throw ApiException('network');
    }
    if (r.statusCode != 200) throw ApiException('status', status: r.statusCode);
    try {
      return jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw ApiException('bad response', status: r.statusCode);
    }
  }

  // ------------------------------------------------------------------ signed-in calls

  Session get _session {
    final s = session;
    if (s == null) throw ApiException('signed out', status: 401);
    return s;
  }

  /// The sign-in request. A server that is briefly away (502, 503, 504, or a connection that fails) is tried twice more,
  /// after 2 and 4 seconds, with the same Google token. A timeout or any other answer is final.
  Future<http.Response> _postSignIn(String idToken) async {
    const pauses = [Duration(seconds: 2), Duration(seconds: 4)];
    for (var attempt = 0;; attempt++) {
      final last = attempt == pauses.length;
      try {
        final r = await _http
            .post(Uri.parse('$_base/v1/auth/google'), headers: {'Content-Type': 'application/json'}, body: jsonEncode({'id_token': idToken}))
            .timeout(const Duration(seconds: 30));
        if (last || !const {502, 503, 504}.contains(r.statusCode)) return r;
      } on TimeoutException {
        throw ApiException('network');
      } catch (_) {
        if (last) throw ApiException('network');
      }
      await _wait(pauses[attempt]);
    }
  }

  /// Trades a Google ID token for our own tokens. The server checks the token with Google.
  Future<AppUser> loginWithGoogle(String idToken) async {
    final r = await _postSignIn(idToken);
    if (r.statusCode != 200) throw ApiException('status', status: r.statusCode);
    try {
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      await _session.setTokens(
        access: j['access_token'] as String,
        refresh: j['refresh_token'] as String,
        expiresInSeconds: j['expires_in'] as int,
        user: j['user'] as Map<String, dynamic>,
      );
      return AppUser.fromJson(j['user'] as Map<String, dynamic>);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('bad response');
    }
  }

  Future<Map<String, dynamic>> _json(http.Response r, {int ok = 200}) {
    if (r.statusCode != ok) {
      var detail = '';
      try {
        detail = (jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>)['detail']?.toString() ?? '';
      } catch (_) {}
      throw ApiException(detail.isEmpty ? 'status' : detail, status: r.statusCode);
    }
    try {
      return Future.value(jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>);
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// Upcoming fasts (Ekadashi, Pradosh, Sankashti, Purnima) for the user's home city, plus their kept fasts.
  Future<FastsSchedule> fasts({int days = 60}) async {
    final j = await _json(await _session.send('GET', '/v1/me/fasts', query: {'days': '$days'}));
    try {
      return FastsSchedule.fromJson(j);
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// Updates which fasts the user keeps for evening-before reminders.
  Future<FastsSchedule> setFasts(List<String> kept, {int days = 60}) async {
    final j = await _json(await _session.send('PUT', '/v1/me/fasts', query: {'days': '$days'}, body: {'fasts': kept}));
    try {
      return FastsSchedule.fromJson(j);
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// Is [date] a good day for [task]? Status 402 when the activity is Premium and the account is free.
  Future<DateCheck> dateCheck(String task, DateTime date, {int? placeId}) async {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    final j = await _json(await _session.send('GET', '/v1/me/datecheck', query: {'task': task, 'date': '${date.year}-$m-$d', 'place_id': ?placeId?.toString()}));
    try {
      return DateCheck.fromJson(j);
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// Good days and times for a task, from [start] for [days] days. Premium: a free account gets status 402.
  /// [placeId] is where it happens (default: the home city); [direction] (east, south, west, north) is for a journey.
  Future<List<MuhurtaDay>> muhurta(String task, {required DateTime start, int days = 31, int? placeId, String? direction}) async {
    final m = start.month.toString().padLeft(2, '0');
    final d = start.day.toString().padLeft(2, '0');
    final j = await _json(await _session.send('GET', '/v1/me/muhurta', query: {
      'task': task, 'start': '${start.year}-$m-$d', 'days': '$days',
      'place_id': ?placeId?.toString(),
      'direction': ?direction,
    }));
    try {
      return [for (final x in j['days'] as List) MuhurtaDay.fromJson(x as Map<String, dynamic>)];
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// The fixed preview at the event location, available to free and Premium accounts.
  Future<MuhurtaPreview> muhurtaPreview(String task, {int? placeId, String? direction}) async {
    final j = await _json(await _session.send('GET', '/v1/me/muhurta/preview', query: {
      'task': task,
      'place_id': ?placeId?.toString(),
      'direction': ?direction,
    }));
    try {
      return MuhurtaPreview.fromJson(j);
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// One day in full for a task: choghadiya slots, Rahu Kaal and the other spans, and the task's verdict. Premium.
  Future<MuhurtaDetail> muhurtaDay(String task, DateTime date, {int? placeId, String? direction}) async {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    final j = await _json(await _session.send('GET', '/v1/me/muhurta/day', query: {
      'task': task, 'date': '${date.year}-$m-$d',
      'place_id': ?placeId?.toString(),
      'direction': ?direction,
    }));
    try {
      return MuhurtaDetail.fromJson(j);
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// The plans on sale and which store is in use. No sign-in needed.
  Future<Plans> plans() async {
    // gateways: what this app can open besides Play. Sent signed in when possible: test users are offered more.
    final s = session;
    final j = s != null && s.hasTokens
        ? await _json(await s.send('GET', '/v1/plans', query: {'gateways': 'razorpay'}))
        : await _getJson(Uri.parse('$_base/v1/plans?gateways=razorpay'));
    try {
      return Plans.fromJson(j, base: _base);
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// The Sounds library for this account: locked tracks come without a file address.
  Future<List<SoundTrack>> sounds() async {
    final j = await _json(await _session.send('GET', '/v1/sounds'));
    try {
      return [for (final t in j['tracks'] as List) SoundTrack.fromJson(t as Map<String, dynamic>)];
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// What happens in the sky over the next [days] days, with what each event means for this person.
  Future<SkyEvents> skyEvents({int days = 60}) async {
    final j = await _json(await _session.send('GET', '/v1/me/sky/events?days=$days'));
    try {
      return SkyEvents.fromJson(j);
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  Future<Subscription> subscription() async => _subscription(await _session.send('GET', '/v1/me/subscription'));

  /// Hands the store's purchase token to the server, which checks it with the store.
  Future<Subscription> buy(String? productId, String purchaseToken, {RenewalPrice? shownPrice}) async {
    final body = <String, Object>{'product_id': ?productId, 'purchase_token': purchaseToken};
    final response = await _session.send('POST', '/v1/me/subscription', body: {
      ...body,
      if (shownPrice != null)
        'shown_price': {'amount_micros': shownPrice.amountMicros, 'currency': shownPrice.currency},
    });
    if (shownPrice != null && (response.statusCode == 400 || response.statusCode == 422)) {
      return _subscription(await _session.send('POST', '/v1/me/subscription', body: body));
    }
    return _subscription(response);
  }

  /// What Razorpay would sell this account, by plan id.
  Future<Map<String, StoreOffer>> razorpayOffers() async {
    final j = await _json(await _session.send('GET', '/v1/me/razorpay/offer'));
    try {
      return (j['plans'] as Map<String, dynamic>).map((id, value) {
        final o = value as Map<String, dynamic>;
        final price = o['price_inr'] as int;
        final trial = o['trial_price_inr'] as int?;
        return MapEntry(
          id,
          StoreOffer(
            price: '₹$price',
            amount: price.toDouble(),
            currencyCode: 'INR',
            trialDays: o['trial_days'] as int?,
            trialPrice: trial == null ? null : '₹$trial',
          ),
        );
      });
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// Makes the subscription the checkout will pay for.
  Future<({String keyId, String subscriptionId, String email})> razorpayCheckout(String productId, {required bool trial}) async {
    final j = await _json(await _session.send('POST', '/v1/me/razorpay/checkout', body: {'product_id': productId, 'trial': trial}));
    try {
      return (keyId: j['key_id'] as String, subscriptionId: j['subscription_id'] as String, email: j['email'] as String);
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// Stops Razorpay auto-pay; access runs to the end of what was paid for.
  Future<Subscription> cancelAutopay() async => _subscription(await _session.send('POST', '/v1/me/subscription/cancel'));

  /// Test store only: stop renewing / end now.
  Future<Subscription> fakeCancel() async => _subscription(await _session.send('POST', '/v1/me/subscription/fake/cancel'));
  Future<Subscription> fakeExpire() async => _subscription(await _session.send('POST', '/v1/me/subscription/fake/expire'));

  /// The one free answer of a hard-paywall account. Status 404 when the paywall does not apply to this account.
  Future<Decision> decision() async => _decision(await _session.send('GET', '/v1/me/decision'));

  /// Asks for it. Once per account: asking again returns the first answer.
  Future<Decision> askDecision({required String choice, String? partnerProfileId, DateTime? date, String? task, String? topic}) async =>
      _decision(await _session.send('POST', '/v1/me/decision', body: {
        'choice': choice,
        'partner_profile_id': ?partnerProfileId,
        'date': ?date?.toIso8601String().substring(0, 10),
        'task': ?task,
        'topic': ?topic,
      }));

  /// What a typed question is about, to confirm before asking. The server does not keep the words.
  Future<TopicGuess> understandDecision(String text, String lang) async {
    final r = await _session.send('POST', '/v1/me/decision/understand', body: {'text': text, 'lang': lang});
    // Only the status: a refusal's detail can repeat what was typed, and errors end up in crash reports.
    if (r.statusCode != 200) throw ApiException('status', status: r.statusCode);
    final j = await _json(r);
    try {
      return TopicGuess.fromJson(j);
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  Future<Decision> _decision(http.Response r) async {
    final j = await _json(r);
    try {
      return Decision.fromJson(j);
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  Future<Subscription> _subscription(http.Response r) async {
    final j = await _json(r);
    try {
      return Subscription.fromJson(j);
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// Whether planet change alerts are on for this account.
  Future<bool> transitAlertsOn() async {
    final j = await _json(await _session.send('GET', '/v1/me/notifications'));
    return j['transit_enabled'] == true;
  }

  Future<void> setTransitAlerts(bool on) async {
    await _json(await _session.send('PUT', '/v1/me/notifications', body: {'transit_enabled': on}));
  }

  /// The bell: the latest messages sent to this account, and how many are unread.
  Future<Inbox> inbox() async {
    final j = await _json(await _session.send('GET', '/v1/me/inbox'));
    try {
      return Inbox.fromJson(j);
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  Future<void> markInboxRead() async {
    final r = await _session.send('POST', '/v1/me/inbox/read');
    if (r.statusCode != 204) throw ApiException('status', status: r.statusCode);
  }

  Future<void> paywallSeen() async {
    final r = await _session.send('POST', '/v1/me/paywall-seen');
    if (r.statusCode != 204) throw ApiException('status', status: r.statusCode);
  }

  Future<bool> offersOn() async {
    final j = await _json(await _session.send('GET', '/v1/me/notifications'));
    return j['offers_enabled'] as bool? ?? true;
  }

  Future<void> setOffers(bool on) async {
    await _json(await _session.send('PUT', '/v1/me/notifications', body: {'offers_enabled': on}));
  }

  /// Whether the tips and reminders (birthday, Moon days, week preview, evening and bedtime) are on for this account.
  Future<bool> extraTipsOn() async {
    final j = await _json(await _session.send('GET', '/v1/me/notifications'));
    return j['extras_enabled'] == true;
  }

  Future<void> setExtraTips(bool on) async {
    await _json(await _session.send('PUT', '/v1/me/notifications', body: {'extras_enabled': on}));
  }

  /// Whether the weekday worship reminder is on for this account (it is off until turned on).
  Future<bool> worshipOn() async {
    final j = await _json(await _session.send('GET', '/v1/me/notifications'));
    return j['worship_enabled'] == true;
  }

  Future<void> setWorship(bool on) async {
    await _json(await _session.send('PUT', '/v1/me/notifications', body: {'worship_enabled': on}));
  }

  /// How often Dhruv may start a chat. Null when the server does not know this setting.
  Future<DhruvFrequency?> dhruvFrequency() async {
    final j = await _json(await _session.send('GET', '/v1/me/notifications'));
    return DhruvFrequency.values.asNameMap()[j['dhruv_frequency']];
  }

  Future<void> setDhruvFrequency(DhruvFrequency value) async {
    await _json(await _session.send('PUT', '/v1/me/notifications', body: {'dhruv_frequency': value.name}));
  }

  /// The daily reminder: on or off, and the local time as "07:30".
  Future<({bool on, String time})> dailyReminder() async {
    final j = await _json(await _session.send('GET', '/v1/me/notifications'));
    final t = (j['daily_time'] as String?) ?? '07:30';
    return (on: j['daily_enabled'] == true, time: t.length >= 5 ? t.substring(0, 5) : '07:30');
  }

  Future<void> setDailyReminder({bool? on, String? time}) async {
    await _json(await _session.send('PUT', '/v1/me/notifications', body: {'daily_enabled': ?on, 'daily_time': ?time}));
  }

  /// The server's daily notification plan for this account. An older server has none: [on] is false.
  Future<({bool on, String? level, Set<String> notifiedToday})> notifyPlan() async {
    final j = await _json(await _session.send('GET', '/v1/me/notifications'));
    return (
      on: j['plan'] == true,
      level: j['push_level'] as String?,
      notifiedToday: {...(j['notified_today'] as List? ?? const []).whereType<String>()},
    );
  }

  Future<void> setPushLevel(String level) async {
    await _json(await _session.send('PUT', '/v1/me/notifications', body: {'push_level': level}));
  }

  /// That the app was opened, or features in it were: names only, used to choose what is sent.
  Future<void> appActivity({bool opened = false, List<String> features = const []}) async {
    await _session.send('POST', '/v1/me/app-activity', body: {'opened': opened, 'features': features});
  }

  Future<void> pushTapped(int id, {required bool opened}) async {
    await _session.send('POST', '/v1/me/notifications/$id/tapped', body: {'opened': opened});
  }

  /// Tells the server where to send this phone's messages. Safe to repeat: the same token is just refreshed.
  Future<void> registerDevice(String token) async {
    await _json(await _session.send('POST', '/v1/me/devices', body: {'token': token, 'platform': 'android', 'dhruv': true, 'plan': 1}), ok: 201); // 201 Created
  }

  Future<AppUser> me() async {
    final j = await _json(await _session.send('GET', '/v1/me'));
    await _session.cacheUser(j);
    return AppUser.fromJson(j);
  }

  /// Only the fields given change. Pass [clearHomePlace] to remove the home city.
  Future<AppUser> updateMe({
    String? language,
    String? consentVersion,
    int? homePlaceId,
    bool clearHomePlace = false,
    String? firstName,
    String? lastName,
    String? dateOfBirth, // YYYY-MM-DD
    String? gender,
    bool clearGender = false,
  }) async {
    final body = <String, Object?>{
      'language': ?language,
      'consent_version': ?consentVersion,
      'home_place_id': ?homePlaceId,
      if (clearHomePlace) 'home_place_id': null,
      'first_name': ?firstName,
      'last_name': ?lastName,
      'date_of_birth': ?dateOfBirth,
      'gender': ?gender,
      if (clearGender) 'gender': null,
    };
    final j = await _json(await _session.send('PATCH', '/v1/me', body: body));
    await _session.cacheUser(j);
    return AppUser.fromJson(j);
  }

  /// Asks which Moon sign the birth details give. Saves nothing.
  Future<MoonSignCheck> moonSignCheck({required String birthDate, String? birthTime, required int placeId, bool placeApproximate = false, String? firstName}) async {
    final r = await _session.send('POST', '/v1/moon-sign', body: {
      'birth_date': birthDate,
      'birth_time': birthTime,
      'place_id': placeId,
      if (placeApproximate) 'birth_place_approximate': true,
      'first_name': firstName,
    });
    try {
      return MoonSignCheck.fromJson(await _json(r));
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// The whole setup page in one request: agreement (first time), language and city (first time), the person's details
  /// and their own birth profile. All of it is saved, or none of it.
  Future<AppUser> setup({
    String? consentVersion,
    String? language,
    int? homePlaceId,
    required String firstName,
    required String lastName,
    required String dateOfBirth, // YYYY-MM-DD
    String? gender,
    String? birthTime, // HH:MM, null when not known
    required int birthPlaceId,
    bool birthPlaceApproximate = false, // the place only stands in for a country or state
    AstrologyKnown? astrologyKnown, // asked outside India only
    int? moonSign, // only when the time is unknown and the Moon changed sign that day
  }) async {
    final body = <String, Object?>{
      'consent_version': ?consentVersion,
      'language': ?language,
      'home_place_id': ?homePlaceId,
      'first_name': firstName,
      'last_name': lastName,
      'date_of_birth': dateOfBirth,
      'gender': gender,
      'birth_time': birthTime,
      'birth_place_id': birthPlaceId,
      if (birthPlaceApproximate) 'birth_place_approximate': true,
      'astrology_known': ?astrologyKnown?.wire,
      'moon_sign': ?moonSign,
    };
    final j = await _json(await _session.send('POST', '/v1/me/setup', body: body));
    await _session.cacheUser(j);
    return AppUser.fromJson(j);
  }

  /// The birth chart of a saved profile. Throws an [ApiException] with status 409 when the birth time is not known.
  Future<Kundli> kundli(String profileId) async {
    final r = await _session.send('GET', '/v1/profiles/$profileId/kundli');
    try {
      return Kundli.fromJson(await _json(r));
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// The Moon chart, Navamsa, D7 or D10 of a saved profile, with a reading for each planet.
  Future<ChartKindData> chartKind(String profileId, String kind) async {
    final j = await _json(await _session.send('GET', '/v1/profiles/$profileId/chart/$kind'));
    try {
      return ChartKindData.fromJson(j);
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  Future<List<BirthProfile>> listProfiles() async {
    final r = await _session.send('GET', '/v1/profiles');
    if (r.statusCode != 200) throw ApiException('status', status: r.statusCode);
    try {
      return (jsonDecode(utf8.decode(r.bodyBytes)) as List).map((e) => BirthProfile.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// Saves a person. [birthTime] is null when it is not known; then [moonSign] is needed if the Moon changed sign that
  /// day. Status 409 when no more people can be saved.
  Future<BirthProfile> createProfile({required String label, required String birthDate, required String? birthTime, required int placeId,
      String? relation, int? moonSign}) async {
    final j = await _json(
      await _session.send('POST', '/v1/profiles', body: {
        'label': label, 'birth_date': birthDate, 'birth_time': birthTime, 'place_id': placeId,
        'relation': ?relation, 'moon_sign': ?moonSign,
      }),
      ok: 201,
    );
    return BirthProfile.fromJson(j);
  }

  /// Changes only the fields in [changes]; a null value clears one (birth_time: not known).
  Future<BirthProfile> updateProfile(String profileId, Map<String, Object?> changes) async {
    final j = await _json(await _session.send('PATCH', '/v1/profiles/$profileId', body: changes));
    return BirthProfile.fromJson(j);
  }

  /// Removes a saved person. One that is already gone counts as removed.
  Future<void> deleteProfile(String profileId) async {
    final r = await _session.send('DELETE', '/v1/profiles/$profileId');
    if (r.statusCode != 204 && r.statusCode != 404) throw ApiException('status', status: r.statusCode);
  }

  /// Sets the birth time of a saved profile (the server works the Moon sign out again).
  Future<BirthProfile> setBirthTime(String profileId, String birthTime) async {
    final j = await _json(await _session.send('PATCH', '/v1/profiles/$profileId', body: {'birth_time': birthTime}));
    return BirthProfile.fromJson(j);
  }

  /// Sets the birth city of a profile saved with only a country or state.
  Future<BirthProfile> setBirthPlace(String profileId, int placeId, {int? moonSign}) async {
    final j = await _json(await _session.send('PATCH', '/v1/profiles/$profileId', body: {'place_id': placeId, 'birth_place_approximate': false, 'moon_sign': ?moonSign}));
    return BirthProfile.fromJson(j);
  }

  /// The signed-in person's own card (their first profile): natal Moon, nakshatra, dasha, today's sky.
  Future<DayCard> myCard({required String lang, DateTime? date, int? placeId}) async {
    final q = <String, String>{'lang': lang};
    if (date != null) {
      q['date'] = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    }
    if (placeId != null) q['place_id'] = '$placeId';
    final j = await _json(await _session.send('GET', '/v1/me/horoscope', query: q));
    try {
      return DayCard.fromJson(j);
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// The "For today" cards for the coming days, for the home-screen widget.
  Future<List<DailyDay>> dailyDays({int? placeId}) async {
    final j = await _json(await _session.send('GET', '/v1/me/horoscope/daily-cards', query: {if (placeId != null) 'place_id': '$placeId'}));
    try {
      return DailyDay.listFrom(j);
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// One short entry per day of a month for the signed-in person's own chart.
  Future<CalendarMonth> calendarMonth(int year, int month) async {
    final m = '$year-${month.toString().padLeft(2, '0')}';
    final j = await _json(await _session.send('GET', '/v1/me/horoscope/month', query: {'month': m}));
    try {
      return CalendarMonth.fromJson(j);
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// A token for the home-screen widget's background refresh. It can only read the widget card, so the background job
  /// never uses the session's rotating refresh token.
  Future<String> widgetToken() async {
    final j = await _json(await _session.send('POST', '/v1/me/widget-token'));
    final token = j['token'];
    if (token is! String || token.isEmpty) throw ApiException('bad response');
    return token;
  }

  /// A dedicated token that can only send a question through the Android notification.
  Future<({String token, DateTime expiresAt})> askToken() async {
    final j = await _json(await _session.send('POST', '/v1/me/ask-token'));
    final token = j['token'];
    final expiresAt = DateTime.tryParse('${j['expires_at']}');
    if (token is! String || token.isEmpty || expiresAt == null) throw ApiException('bad response');
    return (token: token, expiresAt: expiresAt);
  }

  /// The written horoscope for the signed-in person's own profile (built once per day by the server).
  Future<DailyText> dailyHoroscopeText({required String lang, DateTime? date}) async {
    final q = <String, String>{'lang': lang};
    if (date != null) {
      q['date'] = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    }
    final j = await _json(await _session.send('GET', '/v1/me/horoscope/text', query: q));
    final text = j['text'];
    if (text is! String || text.trim().isEmpty) throw ApiException('bad response');
    return DailyText(text.trim(), locked: j['locked'] as bool? ?? false);
  }

  /// The written love and partnership reading for the signed-in person's own chart, with the facts behind it.
  Future<LoveReading> loveReading({required String lang}) async {
    final j = await _json(await _session.send('GET', '/v1/me/reading/love', query: {'lang': lang}));
    final text = j['text'];
    if (text is! String || text.trim().isEmpty) throw ApiException('bad response');
    try {
      return LoveReading(text: text.trim(), facts: LoveFacts.fromJson(j['facts'] as Map<String, dynamic>));
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  Future<DhruvWelcome> dhruvWelcome({required String lang}) async {
    final j = await _json(await _session.send('POST', '/v1/chat/welcome', body: {'lang': lang}));
    try {
      return DhruvWelcome.fromJson(j);
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// The ongoing chat, preferring Dhruv when the server marks the conversation.
  Future<ChatHistory> chatHistory() async {
    final conversations = await _chatConversations();
    final String id;
    if (conversations.isEmpty) {
      final c = await _json(await _session.send('POST', '/v1/chat/conversations', body: <String, dynamic>{}), ok: 201);
      id = c['id'] as String;
    } else {
      id = conversations.firstWhere(
        (c) => c['kind'] == 'dhruv',
        orElse: () => conversations.first,
      )['id'] as String;
    }
    return chatConversation(id);
  }

  /// The thread the Ask tab showed before Dhruv. It stays readable alongside the new conversation.
  Future<ChatHistory?> previousChatHistory() async {
    final conversations = await _chatConversations();
    for (final c in conversations) {
      if (c['kind'] != 'dhruv' && c['topic'] == null) return chatConversation(c['id'] as String);
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> _chatConversations() async {
    final r = await _session.send('GET', '/v1/chat/conversations');
    if (r.statusCode != 200) throw ApiException('status', status: r.statusCode);
    try {
      return List<Map<String, dynamic>>.from(jsonDecode(utf8.decode(r.bodyBytes)) as List);
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  Future<ChatHistory> chatConversation(String id) async {
    final j = await _json(await _session.send('GET', '/v1/chat/conversations/$id'));
    try {
      return ChatHistory(
        id: id,
        kind: j['kind'] as String?,
        messages: [for (final m in j['messages'] as List) ChatMessage.fromJson(m as Map<String, dynamic>)],
      );
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  ApiException _chatError(int? status, Map<String, dynamic> data) => ApiException(
    'status',
    status: status,
    reason: data['reason'] is String ? data['reason'] as String : null,
    premium: data['premium'] is bool ? data['premium'] as bool : null,
    retryAfterSeconds: _replyDelay(data),
    limitKind: _limitKind(data),
  );

  String? _limitKind(Map<String, dynamic> data) => switch (data['limit_kind']) {
    'first_day' => 'first_day',
    'daily' => 'daily',
    _ => null,
  };

  int? _replyDelay(Map<String, dynamic> data) {
    final seconds = data['retry_after_seconds'];
    return seconds is int && seconds > 0 ? seconds : null;
  }

  /// Sends one message and returns the guide's answer as it is written. Fails with status 429 at the daily limit and 503
  /// if the model is down; if it breaks off midway the stream ends with an error and nothing is saved.
  Stream<ChatEvent> sendChat(String conversationId, String text, {required String lang, AskTopic? topic, ChatPhoto? photo}) async* {
    final r = await _session.sendStream(
      'POST', '/v1/chat/conversations/$conversationId/messages/stream',
      body: {
        'text': text, 'lang': lang, 'dhruv': true,
        if (photo != null) 'image': {'mime_type': photo.mimeType, 'data': base64Encode(photo.bytes)},
        if (topic != null) ...{
          'topic': topic.source,
          'topic_label': String.fromCharCodes(topic.label.runes.take(80)),
          'topic_note': String.fromCharCodes(topic.note.runes.take(600)),
        },
      },
    );
    if (r.statusCode == 429) {
      var data = <String, dynamic>{};
      try {
        final body = await r.stream.timeout(const Duration(seconds: 30)).transform(utf8.decoder).join();
        final json = jsonDecode(body);
        if (json is Map<String, dynamic>) data = json;
      } catch (_) {
        // Without a readable reason, the 429 is treated as a rate limit.
      }
      throw _chatError(429, data);
    }
    if (r.statusCode != 200) throw ApiException('status', status: r.statusCode);
    var name = '';
    var data = '';
    var finished = false;
    try {
      await for (final line in r.stream.timeout(const Duration(seconds: 30)).transform(utf8.decoder).transform(const LineSplitter())) {
        if (line.startsWith('event:')) {
          name = line.substring(6).trim();
        } else if (line.startsWith('data:')) {
          data = line.substring(5).trim();
        } else if (line.isEmpty && name.isNotEmpty) {
          final j = jsonDecode(data) as Map<String, dynamic>;
          final e = name;
          name = '';
          data = '';
          if (e == 'delta') {
            yield ChatDelta(j['text'] as String);
          } else if (e == 'replace') {
            yield ChatReplace(j['text'] as String);
          } else if (e == 'done') {
            finished = true;
            final rawAction = j['action'];
            final action = rawAction is Map && rawAction['type'] is String ? rawAction['type'] as String : null;
            final source = switch (j['reply']) {
              {'source': final String value} => value,
              _ => null,
            };
            yield ChatDone(j['remaining_today'] as int, retryAfterSeconds: _replyDelay(j),
              limitKind: _limitKind(j), replySource: source, action: action, followup: DhruvFollowup.tryParse(j['followup']));
            return;
          } else if (e == 'error') {
            throw _chatError(j['status'] as int?, j);
          }
        }
      }
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('network');
    }
    if (!finished) throw ApiException('network'); // the connection ended before the answer did
  }

  /// The events Dhruv follows and the offers still waiting for an answer, soonest first.
  Future<List<DhruvFollowup>> followups() async {
    final j = await _json(await _session.send('GET', '/v1/me/dhruv/followups'));
    final items = j['items'];
    if (items is! List) throw ApiException('bad response');
    return [for (final i in items) ?DhruvFollowup.tryParse(i)];
  }

  /// "Yes, ask me how it went." Status 404 when the offer is gone, 409 when ten are kept already.
  Future<void> acceptFollowup(String id) async {
    await _json(await _session.send('POST', '/v1/me/dhruv/followups/${Uri.encodeComponent(id)}/accept'));
  }

  /// "No", or "not any more". Status 404 when it is already gone.
  Future<void> deleteFollowup(String id) async {
    final r = await _session.send('DELETE', '/v1/me/dhruv/followups/${Uri.encodeComponent(id)}');
    if (r.statusCode != 204) throw ApiException('status', status: r.statusCode);
  }

  /// Tells the server that the person has Dhruv in front of them.
  Future<void> dhruvSeen() async {
    final r = await _session.send('POST', '/v1/me/dhruv/seen');
    if (r.statusCode != 204) throw ApiException('status', status: r.statusCode);
  }

  /// Deletes the chat with the guide, so the next one starts empty.
  Future<void> deleteChat(String conversationId) async {
    final r = await _session.send('DELETE', '/v1/chat/conversations/$conversationId');
    if (r.statusCode != 204) throw ApiException('status', status: r.statusCode);
  }

  /// Sends an in-app report on a Dhruv reply.
  Future<void> reportDhruvReply({
    required String reason,
    required String messageText,
    String? note,
    String? conversationId,
  }) async {
    final trimmedText = String.fromCharCodes(messageText.trim().runes.take(4000));
    final rawNote = note?.trim();
    final trimmedNote = rawNote == null || rawNote.isEmpty
        ? null
        : String.fromCharCodes(rawNote.runes.take(500));
    final r = await _session.send(
      'POST',
      '/v1/chat/reports',
      body: {
        'reason': reason,
        'message_text': trimmedText,
        'note': ?trimmedNote,
        'conversation_id': ?conversationId,
      },
    );
    if (r.statusCode != 201 && r.statusCode != 200) {
      throw ApiException('status', status: r.statusCode);
    }
  }

  /// A short written summary of the match with another saved profile (built once by the server).
  Future<String> matchSummary(String profileId, {required String lang, bool swap = false}) async {
    final j = await _json(await _session.send('GET', '/v1/me/match/$profileId/summary', query: {'lang': lang, if (swap) 'swap': 'true'}));
    final text = j['text'];
    if (text is! String || text.trim().isEmpty) throw ApiException('bad response');
    return text.trim();
  }

  /// The day's five planet cards for the signed-in person's own chart (written once a day by the server).
  Future<List<PlanetCard>> planetCards({required String lang, DateTime? date}) async {
    final q = <String, String>{'lang': lang};
    if (date != null) {
      q['date'] = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    }
    final j = await _json(await _session.send('GET', '/v1/me/horoscope/planets', query: q));
    try {
      final cards = [for (final c in j['cards'] as List) PlanetCard.fromJson(c as Map<String, dynamic>)];
      if (cards.isEmpty) throw ApiException('bad response');
      return cards;
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// The 36-point match between the signed-in person and another saved profile ([swap]: the other person first).
  Future<MatchResult> matchWith(String profileId, {bool swap = false}) async {
    final j = await _json(await _session.send('GET', '/v1/me/match/$profileId', query: swap ? {'swap': 'true'} : null));
    try {
      return MatchResult.fromJson(j);
    } catch (_) {
      throw ApiException('bad response');
    }
  }

  /// [pushToken] is this phone's push token, so the server stops sending it messages.
  Future<void> logout({String? pushToken}) async {
    final refresh = _session.refreshToken;
    if (refresh == null) return;
    try {
      await _http
          .post(Uri.parse('$_base/v1/auth/logout'), headers: {'Content-Type': 'application/json'}, body: jsonEncode({'refresh_token': refresh, 'push_token': ?pushToken}))
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      // best effort: the local session is cleared either way
    }
  }

  /// Permanently deletes the account and everything attached to it.
  Future<void> deleteAccount() async {
    final r = await _session.send('DELETE', '/v1/me');
    if (r.statusCode != 204) throw ApiException('status', status: r.statusCode);
  }
}
