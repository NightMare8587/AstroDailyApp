// Generated from test/helpers.dart (FakeApi) for the dummy app: no network.
// ignore_for_file: unused_import
import 'dart:async';
import 'dart:convert';

import '../../core/api/api_client.dart';
import '../../core/api/billing.dart';
import '../../core/api/calendar.dart';
import '../../core/api/chat.dart';
import '../../core/api/daily_cards.dart';
import '../../core/api/decision.dart';
import '../../core/api/fasts.dart';
import '../../core/api/followups.dart';
import '../../core/api/inbox.dart';
import '../../core/api/kundli.dart';
import '../../core/api/love.dart';
import '../../core/api/match.dart';
import '../../core/api/models.dart';
import '../../core/api/muhurta.dart';
import '../../core/api/planet_cards.dart';
import '../../core/api/sky.dart';
import '../../core/api/sounds.dart';
import '../../core/app_moments/moment_rules.dart' show UpdateMode;
import 'fixtures.dart';

class Call {
  Call(this.rashi, this.lang, this.date, this.placeId);
  final int rashi;
  final String lang;
  final DateTime? date;
  final int? placeId;
}

const pune = Place(id: 1259229, name: 'Pune', nameHi: 'पुणे', state: 'Maharashtra', district: 'Pune Division', latitude: 18.51957, longitude: 73.85535);
const punaura = Place(id: 2, name: 'Punaura', state: 'Bihar', district: 'Gaya');
const delhi = Place(id: 1273294, name: 'Delhi', nameHi: 'दिल्ली', state: 'Delhi', district: 'Central Delhi', latitude: 28.65195, longitude: 77.23149);
const london = Place(id: 2643743, name: 'London', nameHi: 'लंदन', state: 'England', latitude: 51.50853, longitude: -0.12574, countryCode: 'GB', countryName: 'United Kingdom', countryNameHi: 'यूनाइटेड किंगडम');
const allPlaces = [pune, punaura, delhi, london];
const countries = [
  PlaceCountry(code: 'CA', name: 'Canada', nameHi: 'कनाडा', placeId: 6167865),
  PlaceCountry(code: 'IN', name: 'India', nameHi: 'भारत', placeId: 1275339),
  PlaceCountry(code: 'SG', name: 'Singapore', nameHi: 'सिंगापुर', placeId: 1880252),
];

/// An answer from Dhruv with one date behind the lock (30 January 2027).
DecisionAnswer sampleAnswer(String choice) => DecisionAnswer(
      choice: choice,
      question: const Named('Should I take this job?', 'क्या मैं यह नौकरी लूँ?'),
      messages: const [Named('First message.', 'पहला संदेश।'), Named('Second message.', 'दूसरा संदेश।'), Named('Third message.', 'तीसरा संदेश।')],
      whenLine: const Named('Your dates to say yes and to join', 'हाँ कहने और जुड़ने की तारीखें'),
      when: DecisionWhen(groups: [
        DecisionDates(task: 'job', days: [MuhurtaDay(date: DateTime(2027, 1, 30), rating: 'best', windows: const [], avoid: const [])]),
      ]),
    );

class SampleApi extends ApiClient {
  SampleApi({this.fail = false, Map<String, dynamic>? json})
      : _json = json ?? jsonDecode(fx_rashi_card) as Map<String, dynamic>;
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
  Completer<void>?
      holdUpdate; // when set, updateMe answers only once the test completes it
  bool createFails = false;
  Map<String, Object?>? lastCreate;
  Map<String, Object?>? lastUpdate;
  Map<String, Object?>? lastSetup;
  MoonSignCheck checkResult = const MoonSignCheck(candidates: [4], needsChoice: false, moonSign: 4);
  bool checkFails = false;
  Completer<void>?
      holdSetup; // when set, setup answers only once the test completes it
  final checks = <Map<String, Object?>>[];
  bool kundliFails = false;
  final kundliCalls = <String>[];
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
    if (meFails401 || account == null) {
      throw ApiException('signed out', status: 401);
    }
    return account!;
  }

  @override
  Future<AppUser> updateMe({
    String? language,
    String? consentVersion,
    int? homePlaceId,
    bool clearHomePlace = false,
    String? firstName,
    String? lastName,
    String? dateOfBirth,
    String? gender,
    bool clearGender = false,
  }) async {
    if (updateFails) throw ApiException('status', status: 500);
    log.add(
      'update:${[
        if (language != null) 'lang=$language',
        if (consentVersion != null) 'consent=$consentVersion',
        if (homePlaceId != null) 'home=$homePlaceId',
        if (clearHomePlace) 'home=null',
        if (firstName != null) 'first=$firstName',
        if (lastName != null) 'last=$lastName',
        if (dateOfBirth != null) 'dob=$dateOfBirth',
        if (gender != null) 'gender=$gender',
        if (clearGender) 'gender=null'
      ].join(',')}',
    );
    if (holdUpdate != null) await holdUpdate!.future;
    lastUpdate = {'language': language, 'consent': consentVersion, 'home': homePlaceId, 'clear': clearHomePlace, 'first': firstName, 'last': lastName, 'dob': dateOfBirth, 'gender': gender};
    final a = account!;
    final place = homePlaceId == null ? (clearHomePlace ? null : a.homePlace) : allPlaces.firstWhere((p) => p.id == homePlaceId, orElse: () => Place(id: homePlaceId, name: 'Place $homePlaceId'));
    final first = firstName ?? a.firstName;
    final last = lastName ?? a.lastName;
    final dob = dateOfBirth ?? a.dateOfBirth;
    account = AppUser(
      id: a.id,
      email: a.email,
      name: a.name,
      firstName: first,
      lastName: last,
      dateOfBirth: dob,
      gender: clearGender ? null : (gender ?? a.gender),
      onboarded: first != null && last != null && dob != null,
      language: language ?? a.language,
      consentVersion: consentVersion ?? a.consentVersion,
      homePlace: place,
    );
    return account!;
  }

  @override
  Future<MoonSignCheck> moonSignCheck({required String birthDate, String? birthTime, required int placeId, bool placeApproximate = false, String? firstName}) async {
    checks.add({'date': birthDate, 'time': birthTime, 'place': placeId, 'name': firstName, if (placeApproximate) 'approximate': true});
    log.add('check');
    if (checkFails) throw ApiException('network');
    return checkResult;
  }

  @override
  Future<AppUser> setup({
    String? consentVersion,
    String? language,
    int? homePlaceId,
    required String firstName,
    required String lastName,
    required String dateOfBirth,
    String? gender,
    String? birthTime,
    required int birthPlaceId,
    bool birthPlaceApproximate = false,
    AstrologyKnown? astrologyKnown,
    int? moonSign,
  }) async {
    log.add('setup');
    if (updateFails) throw ApiException('status', status: 500);
    if (holdSetup != null) await holdSetup!.future;
    lastSetup = {
      'consent': consentVersion, 'language': language, 'home': homePlaceId, 'first': firstName, 'last': lastName,
      'dob': dateOfBirth, 'gender': gender, 'time': birthTime, 'place': birthPlaceId, 'moon': moonSign,
      if (birthPlaceApproximate) 'approximate': true,
      if (astrologyKnown != null) 'astrology': astrologyKnown.wire,
    };
    final a = account!;
    account = AppUser(
      id: a.id, email: a.email, name: a.name, firstName: firstName, lastName: lastName, dateOfBirth: dateOfBirth, gender: gender,
      onboarded: true, language: language ?? a.language, consentVersion: consentVersion ?? a.consentVersion,
      homePlace: homePlaceId == null ? a.homePlace : allPlaces.firstWhere((p) => p.id == homePlaceId, orElse: () => Place(id: homePlaceId, name: 'Place $homePlaceId')),
    );
    profiles
      ..clear()
      ..add(BirthProfile(id: 'p1', label: 'Me', birthDate: dateOfBirth, birthTime: birthTime, placeName: 'Pune, Maharashtra', moonSign: moonSign ?? 4, placeApproximate: birthPlaceApproximate));
    return account!;
  }

  bool calendarFails = false;
  final calendarCalls = <String>[];

  /// A month with a known pattern: day 3 good (score 4), day 4 go-easy (score 2), day 10 full moon, day 20 new moon,
  /// day 11 Ekadashi, the rest plain.
  @override
  Future<CalendarMonth> calendarMonth(int year, int month) async {
    calendarCalls.add('$year-$month');
    if (calendarFails) throw ApiException('network');
    final last = DateTime(year, month + 1, 0).day;
    return CalendarMonth(
      year: year,
      month: month,
      days: [
        for (var d = 1; d <= last; d++)
          CalendarDay(
            date: DateTime(year, month, d),
            score: d == 3
                ? 4
                : d == 4
                    ? 2
                    : 3,
            tithi: d == 10
                ? 15
                : d == 20
                    ? 30
                    : d == 11
                        ? 26
                        : 5,
            tithiName: d == 10
                ? const Named('Purnima', 'पूर्णिमा')
                : d == 20
                    ? const Named('Amavasya', 'अमावस्या')
                    : const Named('Panchami', 'पंचमी'),
            paksha: d <= 10 ? 'shukla' : 'krishna',
            moon: d == 10
                ? 'full'
                : d == 20
                    ? 'new'
                    : null,
            special: d == 10
                ? 'special_purnima'
                : d == 11
                    ? 'special_ekadashi'
                    : null,
            locked: lockedAfterDay != null && d > lockedAfterDay!,
            festivals: d == 14
                ? const [
                    Named('Diwali (Lakshmi Puja)', 'दिवाली (लक्ष्मी पूजा)'),
                  ]
                : const [],
          ),
      ],
    );
  }

  // ---- subscriptions. The generic suite runs as a paying account; premium tests set `sub` to free.
  Subscription sub = const Subscription(premium: true, plan: 'monthly', provider: 'fake');
  Plans plansResult = const Plans(provider: 'fake', plans: [
    Plan(id: 'monthly', periodDays: 30, priceInr: 49, trialDays: 7),
    Plan(id: 'yearly', periodDays: 365, priceInr: 399, trialDays: 7),
  ]);
  final bought = <String>[]; // purchase tokens the server was given
  bool windowsLocked = false; // the card comes without its times
  int? lockedAfterDay; // calendar days after this one are locked
  bool dailyTextLocked = false; // a free account: only the opening of the paragraph, marked locked
  bool planetsLocked = false; // a free account: only the relationships card has its words
  bool buyFails = false;
  bool storeTrial = false; // the store says it was a trial (a real server asks Google)

  List<SoundTrack> soundTracks = const [];
  SkyEvents skyResult = SkyEvents(moonSign: 2, events: _skyEvents);
  bool skyFails = false;
  @override
  Future<SkyEvents> skyEvents({int days = 60}) async {
    if (skyFails) throw ApiException('network');
    return skyResult;
  }

  @override
  Future<List<SoundTrack>> sounds() async => soundTracks;

  // ---- the hard paywall: the server's answer, with its dates only when the account is not locked
  DecisionAnswer? decisionAnswer; // what has been answered; null until asked
  bool decisionFails = false;
  bool hardPaywallOff = false; // the server switched it off: 404
  final asked = <Map<String, Object?>>[];

  Decision _decisionNow() {
    if (hardPaywallOff) throw ApiException('status', status: 404);
    if (decisionFails) throw ApiException('network');
    final locked = account!.locked;
    final a = decisionAnswer;
    return Decision(
      locked: locked,
      answer: a == null || !locked ? a : DecisionAnswer(choice: a.choice, task: a.task, question: a.question, messages: a.messages, whenLine: a.whenLine),
    );
  }

  @override
  Future<Decision> decision() async {
    log.add('decision');
    return _decisionNow();
  }

  @override
  Future<Decision> askDecision({required String choice, String? partnerProfileId, DateTime? date, String? task, String? topic}) async {
    log.add('ask-decision');
    asked.add({'choice': choice, 'partner': partnerProfileId, 'date': date, 'task': task, 'topic': ?topic});
    if (!decisionFails) decisionAnswer ??= sampleAnswer(choice);
    return _decisionNow();
  }

  TopicGuess guess = const TopicGuess(kind: 'topic', topic: 'travel', line: 'You’re asking about working abroad. Did I get that right?');
  Object? understandError; // thrown by the next calls
  final understood = <(String, String)>[]; // (text, lang)

  @override
  Future<TopicGuess> understandDecision(String text, String lang) async {
    log.add('understand');
    understood.add((text, lang));
    if (understandError case final e?) throw e;
    return guess;
  }

  @override
  Future<Plans> plans() async => plansResult;

  UpdateMode updateAnswer = UpdateMode.none; // what the server says about this build
  final updateAsks = <int>[];
  Completer<void>? holdUpdateAnswer;

  @override
  Future<UpdateMode> updateMode(int build) async {
    updateAsks.add(build);
    if (holdUpdateAnswer != null) await holdUpdateAnswer!.future;
    return updateAnswer;
  }

  @override
  Future<Subscription> subscription() async => sub;

  @override
  Future<Subscription> buy(String? productId, String purchaseToken) async {
    if (buyFails) throw ApiException('status', status: 503);
    bought.add(purchaseToken);
    if (account?.hardPaywall ?? false) account = account!.withAccess(hardPaywall: true, locked: false);
    final trial = storeTrial || purchaseToken.contains(':trial:');
    return sub = Subscription(
        premium: true, plan: productId, expiresAt: DateTime.now().add(Duration(days: trial ? 7 : 30)), autoRenewing: true, trial: trial, provider: 'fake');
  }

  @override
  Future<Subscription> fakeCancel() async => sub = Subscription(
        premium: true,
        plan: sub.plan,
        expiresAt: sub.expiresAt,
        autoRenewing: false,
        trial: sub.trial,
        provider: 'fake',
      );

  @override
  Future<Subscription> fakeExpire() async => sub = const Subscription(premium: false, provider: 'fake');

  // ---- muhurta: every third day is avoided, the others are best (first) or good
  final muhurtaCalls = <(String, int)>[]; // month requests: (task, days)
  final muhurtaDayCalls = <(String, DateTime)>[];
  bool muhurtaLocked = false;

  static String _hhmm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  static MuhurtaWindow _window(DateTime start, DateTime end, String task) => MuhurtaWindow(
        start: _hhmm(start),
        end: _hhmm(end),
        startAt: start,
        endAt: end,
        reasons: [const Named('Thursday is a favourable day', 'गुरुवार शुभ दिन है'), Named('$task window', '$task विंडो')],
      );

  static DaySpan _span(String key, Named name, String start, String end, DateTime at) =>
      DaySpan(key: key, name: name, start: start, end: end, startAt: at, endAt: at.add(const Duration(minutes: 80)));

  final muhurtaWhere = <(int?, String?)>[]; // (place id, direction) of every muhurta request
  MuhurtaDay _muhurtaDay(String task, DateTime date, int i) => MuhurtaDay(
        date: DateTime(date.year, date.month, date.day),
        rating: i % 3 == 2 ? 'avoid' : (i == 0 ? 'best' : 'good'),
        windows: i % 3 == 2
            ? const []
            : [
                _window(
                  DateTime.utc(date.year, date.month, date.day, 9, 30),
                  DateTime.utc(date.year, date.month, date.day, 10, 45),
                  task,
                ),
              ],
        avoid: i % 3 == 2
            ? [const Named('A Rikta tithi is avoided', 'रिक्ता तिथि वर्जित है')]
            : const [],
      );

  List<String> keptFasts = [];
  List<FastDay> upcomingFastDays = [
    FastDay(
      kind: 'ekadashi',
      date: DateTime(2026, 1, 14),
      name: const Named('Krishna Ekadashi', 'कृष्ण एकादशी'),
      paksha: 'krishna',
      parana: FastWindow(date: DateTime(2026, 1, 15), start: '07:15', end: '09:21'),
    ),
    FastDay(
      kind: 'pradosh',
      date: DateTime(2026, 1, 16),
      name: const Named('Krishna Pradosh', 'कृष्ण प्रदोष'),
      paksha: 'krishna',
      pradoshKaal: FastWindow(date: DateTime(2026, 1, 16), start: '17:46', end: '20:28'),
    ),
    FastDay(
      kind: 'sankashti',
      date: DateTime(2026, 2, 5),
      name: const Named('Sankashti Chaturthi', 'संकष्टी चतुर्थी'),
      paksha: 'krishna',
      moonrise: '21:39',
    ),
    FastDay(
      kind: 'purnima',
      date: DateTime(2026, 2, 1),
      name: const Named('Purnima', 'पूर्णिमा'),
      paksha: 'shukla',
      moonrise: '17:31',
    ),
  ];
  bool fastsFail = false;

  @override
  Future<FastsSchedule> fasts({int days = 60}) async {
    if (fastsFail) throw ApiException('status', status: 500);
    return FastsSchedule(
      kept: List.of(keptFasts),
      timezone: 'Asia/Kolkata',
      place: account?.homePlace,
      fasts: List.of(upcomingFastDays),
    );
  }

  @override
  Future<FastsSchedule> setFasts(List<String> kept, {int days = 60}) async {
    if (fastsFail) throw ApiException('status', status: 500);
    keptFasts = List.of(kept);
    return FastsSchedule(
      kept: List.of(keptFasts),
      timezone: 'Asia/Kolkata',
      place: account?.homePlace,
      fasts: List.of(upcomingFastDays),
    );
  }

  @override
  Future<List<MuhurtaDay>> muhurta(String task, {required DateTime start, int days = 31, int? placeId, String? direction}) async {
    muhurtaCalls.add((task, days));
    muhurtaWhere.add((placeId, direction));
    if (muhurtaLocked) throw ApiException('premium_required', status: 402);
    return [for (var i = 0; i < days; i++) _muhurtaDay(task, DateTime(start.year, start.month, start.day + i), i)];
  }

  @override
  Future<MuhurtaPreview> muhurtaPreview(String task, {int? placeId, String? direction}) async {
    throw ApiException('not_found', status: 404);
  }

  @override
  Future<MuhurtaDetail> muhurtaDay(String task, DateTime date, {int? placeId, String? direction}) async {
    muhurtaDayCalls.add((task, date));
    muhurtaWhere.add((placeId, direction));
    if (muhurtaLocked) throw ApiException('premium_required', status: 402);
    final now = DateTime.now();
    final isToday = now.year == date.year && now.month == date.month && now.day == date.day;
    // Today the first slot started half an hour ago, so one is running now; other days sit at fixed morning hours.
    final base = isToday ? now.toUtc().subtract(const Duration(minutes: 30)) : DateTime.utc(date.year, date.month, date.day, 1);
    const names = [('Shubh', 'शुभ', 'good'), ('Rog', 'रोग', 'bad'), ('Udveg', 'उद्वेग', 'bad'), ('Char', 'चर', 'neutral'), ('Labh', 'लाभ', 'good'), ('Amrit', 'अमृत', 'good'), ('Kaal', 'काल', 'bad'), ('Shubh', 'शुभ', 'good')];
    final slots = [
      for (var i = 0; i < 16; i++)
        ChoghadiyaSlot(
          name: Named(names[i % 8].$1, names[i % 8].$2),
          start: _hhmm(base.add(Duration(minutes: 80 * i))),
          end: _hhmm(base.add(Duration(minutes: 80 * (i + 1)))),
          startAt: base.add(Duration(minutes: 80 * i)),
          endAt: base.add(Duration(minutes: 80 * (i + 1))),
          nature: names[i % 8].$3,
          night: i >= 8,
        ),
    ];
    final first = _muhurtaDay(task, date, isToday ? 0 : 1);
    return MuhurtaDetail(
      date: DateTime(date.year, date.month, date.day),
      sunrise: '06:30',
      sunset: '17:30',
      tithi: const Named('Dashami', 'दशमी'),
      paksha: 'shukla',
      nakshatra: const Named('Hasta', 'हस्त'),
      choghadiya: slots,
      spans: [
        // Rahu Kaal is the second slot, as on a real day: spans are eighths of the daytime.
        _span('rahu_kaal', const Named('Rahu Kaal', 'राहु काल'), '10:53', '12:09', base.add(const Duration(minutes: 80))),
        _span('abhijit', const Named('Abhijit Muhurat', 'अभिजित मुहूर्त'), '11:50', '12:38', base.add(const Duration(minutes: 240))),
      ],
      muhurtas: [
        for (var i = 0; i < 15; i++)
          DayMuhurta(
            number: i + 1,
            name: Named(['Rudra', 'Ahi', 'Mitra', 'Pitru', 'Vasu', 'Varaha', 'Vishvedeva', 'Vidhi', 'Satamukhi', 'Puruhuta', 'Vahini', 'Naktancara', 'Varuna', 'Aryaman', 'Bhaga'][i], ['रुद्र', 'आहि', 'मित्र', 'पितृ', 'वसु', 'वाराह', 'विश्वेदेवा', 'विधि', 'सतमुखी', 'पुरुहूत', 'वाहिनी', 'नक्तनकरा', 'वरुण', 'अर्यमन्', 'भग'][i]),
            start: _hhmm(base.add(Duration(minutes: 40 * i))),
            end: _hhmm(base.add(Duration(minutes: 40 * (i + 1)))),
            startAt: isToday
                ? now
                    .toUtc()
                    .subtract(const Duration(minutes: 10))
                    .add(Duration(minutes: 40 * (i - 5)))
                : base.add(Duration(minutes: 40 * i)),
            endAt: isToday
                ? now
                    .toUtc()
                    .subtract(const Duration(minutes: 10))
                    .add(Duration(minutes: 40 * (i - 4)))
                : base.add(Duration(minutes: 40 * (i + 1))),
            good: const [
              false,
              false,
              true,
              false,
              true,
              true,
              true,
              true,
              true,
              false,
              false,
              false,
              true,
              true,
              false,
            ][i],
          ),
      ],
      task: first,
    );
  }

  // ---- push alerts
  bool transitOn = false;
  bool alertsFail = false;
  final registeredTokens = <String>[];
  bool offersOnFlag = true;
  int paywallViews = 0;
  bool paywallSeenFails = false;

  @override
  Future<void> paywallSeen() async {
    paywallViews++;
    if (paywallSeenFails) throw ApiException('network');
  }

  @override
  Future<bool> offersOn() async => offersOnFlag;

  @override
  Future<void> setOffers(bool on) async {
    if (alertsFail) throw ApiException('network');
    offersOnFlag = on;
  }

  @override
  Future<bool> transitAlertsOn() async => transitOn;

  @override
  Future<void> setTransitAlerts(bool on) async {
    if (alertsFail) throw ApiException('network');
    transitOn = on;
  }

  var inboxItems = <InboxItem>[];
  var markedRead = 0;
  bool inboxFail = false;

  @override
  Future<Inbox> inbox() async {
    if (inboxFail) throw ApiException('network');
    return Inbox(unread: inboxItems.where((m) => !m.read).length, items: inboxItems);
  }

  @override
  Future<void> markInboxRead() async {
    markedRead++;
    inboxItems = [for (final m in inboxItems) InboxItem(id: m.id, title: m.title, body: m.body, action: m.action, at: m.at, read: true)];
  }

  bool worshipOnFlag = false;

  @override
  Future<bool> worshipOn() async => worshipOnFlag;

  @override
  Future<void> setWorship(bool on) async {
    if (alertsFail) throw ApiException('network');
    worshipOnFlag = on;
  }

  bool extraOn = true;

  @override
  Future<bool> extraTipsOn() async => extraOn;

  @override
  Future<void> setExtraTips(bool on) async {
    if (alertsFail) throw ApiException('network');
    extraOn = on;
  }

  var dailyOn = false;
  var dailyTime = '07:30';

  @override
  Future<({bool on, String time})> dailyReminder() async => (on: dailyOn, time: dailyTime);

  @override
  Future<void> setDailyReminder({bool? on, String? time}) async {
    if (alertsFail) throw ApiException('network');
    if (on != null) dailyOn = on;
    if (time != null) dailyTime = time;
  }

  @override
  Future<void> registerDevice(String token) async => registeredTokens.add(token);

  Map<String, dynamic>? kundliJson; // a different chart answer for one test

  @override
  Future<Kundli> kundli(String profileId) async {
    kundliCalls.add(profileId);
    log.add('kundli');
    if (kundliFails) throw ApiException('network');
    return Kundli.fromJson(kundliJson ?? jsonDecode(fx_kundli) as Map<String, dynamic>);
  }

  @override
  Future<List<BirthProfile>> listProfiles() async {
    log.add('profiles');
    return List.of(profiles);
  }

  @override
  Future<BirthProfile> createProfile({required String label, required String birthDate, required String? birthTime, required int placeId, String? relation, int? moonSign}) async {
    log.add('create');
    lastCreate = {'label': label, 'date': birthDate, 'time': birthTime, 'place': placeId, 'relation': ?relation, 'moon': ?moonSign};
    if (createFails) throw ApiException('status', status: 422);
    if (createOverLimit) throw ApiException('Profile limit reached. Delete one first.', status: 409);
    final p = BirthProfile(id: 'p${profiles.length + 1}', label: label, birthDate: birthDate, birthTime: birthTime, placeName: 'Pune, Maharashtra',
        placeId: placeId, relation: relation, moonSign: moonSign);
    profiles.add(p);
    return p;
  }

  bool createOverLimit = false;
  final updates = <(String, Map<String, Object?>)>[];

  @override
  Future<BirthProfile> updateProfile(String profileId, Map<String, Object?> changes) async {
    log.add('updateProfile');
    updates.add((profileId, changes));
    final i = profiles.indexWhere((p) => p.id == profileId);
    final old = profiles[i];
    T pick<T>(String key, T before) => changes.containsKey(key) ? changes[key] as T : before;
    return profiles[i] = BirthProfile(id: old.id, label: pick('label', old.label), birthDate: pick('birth_date', old.birthDate),
        birthTime: pick<String?>('birth_time', old.birthTime), placeName: old.placeName, placeId: pick<int?>('place_id', old.placeId),
        moonSign: pick<int?>('moon_sign', old.moonSign), relation: pick<String?>('relation', old.relation));
  }

  bool deleteProfileFails = false;

  @override
  Future<void> deleteProfile(String profileId) async {
    log.add('deleteProfile:$profileId');
    if (deleteProfileFails) throw ApiException('status', status: 500);
    profiles.removeWhere((p) => p.id == profileId);
  }

  bool placeFails = false;
  Map<String, Object?>? lastSetPlace;

  @override
  Future<BirthProfile> setBirthPlace(String profileId, int placeId, {int? moonSign}) async {
    lastSetPlace = {'id': profileId, 'place': placeId, 'moon': moonSign};
    if (placeFails) throw ApiException('status', status: 500);
    final i = profiles.indexWhere((p) => p.id == profileId);
    final old = profiles[i];
    return profiles[i] = BirthProfile(id: old.id, label: old.label, birthDate: old.birthDate, birthTime: old.birthTime, placeName: 'London', moonSign: moonSign ?? old.moonSign);
  }

  bool countriesFail = false; // an older server answers 404
  Map<String, List<PlaceState>> states = const {
    'CA': [PlaceState(name: 'British Columbia', placeId: 6173331), PlaceState(name: 'Ontario', placeId: 6167865)],
  };

  @override
  Future<List<PlaceCountry>> placeCountries() async {
    if (countriesFail) throw ApiException('status', status: 404);
    return countries;
  }

  @override
  Future<List<PlaceState>> placeStates(String country) async {
    if (countriesFail) throw ApiException('status', status: 404);
    return states[country] ?? const [];
  }

  bool timeFails = false;
  Map<String, String>? lastSetTime;

  @override
  Future<BirthProfile> setBirthTime(String profileId, String birthTime) async {
    lastSetTime = {'id': profileId, 'time': birthTime};
    if (timeFails) throw ApiException('status', status: 500);
    final i = profiles.indexWhere((p) => p.id == profileId);
    final old = profiles[i];
    final p = BirthProfile(id: old.id, label: old.label, birthDate: old.birthDate, birthTime: birthTime, placeName: old.placeName, moonSign: old.moonSign, placeApproximate: old.placeApproximate);
    profiles[i] = p;
    return p;
  }

  bool dailyTextFails = false;
  var widgetTokens = 0;

  @override
  Future<String> widgetToken() async => 'widget-token-${++widgetTokens}';

  Completer<void>? holdDailyText;
  final textCalls = <(String, DateTime?)>[];
  String dailyText = 'A steady day. Take one thing at a time.';

  String loveText = 'You value loyalty and calm companionship.';
  bool loveFails = false;
  int loveCalls = 0;

  @override
  Future<LoveReading> loveReading({required String lang}) async {
    loveCalls++;
    if (loveFails) throw ApiException('status', status: 503);
    final j = jsonDecode(fx_love)
        as Map<String, dynamic>;
    return LoveReading(
      text: loveText,
      facts: LoveFacts.fromJson(j['facts'] as Map<String, dynamic>),
    );
  }

  List<ChatMessage> chatSaved = [];
  bool chatLoadFails = false;
  int? chatSendStatus; // when set, a send fails with this status
  int chatLeft = 29;
  final chatSent = <String>[];

  @override
  Future<DhruvWelcome> dhruvWelcome({required String lang}) async {
    throw ApiException('status', status: 404); // default fixture represents the previous API
  }

  @override
  Future<ChatHistory> chatHistory() async {
    if (chatLoadFails) throw ApiException('status', status: 500);
    return ChatHistory(id: 'c1', messages: List.of(chatSaved));
  }

  final dateChecks = <(String, DateTime)>[];
  bool dateCheckFull = true; // false plays a free account

  @override
  Future<DateCheck> dateCheck(String task, DateTime date, {int? placeId}) async {
    dateChecks.add((task, date));
    if (!dateCheckFull && !{'travel', 'celebration', 'job'}.contains(task)) {
      throw ApiException('premium_required', status: 402);
    }
    final day = DateTime(date.year, date.month, date.day);
    return DateCheck(
      task: task,
      date: day,
      rating: date.day.isEven ? 'avoid' : 'good',
      reason: date.day.isEven ? const Named('Tuesday is avoided for it', 'मंगलवार वर्जित है') : const Named('Thursday is a favourable day', 'गुरुवार शुभ दिन है'),
      full: dateCheckFull,
      reasons: dateCheckFull ? const [Named('Thursday is a favourable day', 'गुरुवार शुभ दिन है'), Named('Pushya nakshatra is favourable', 'पुष्य नक्षत्र शुभ है')] : const [],
      windows: dateCheckFull ? [MuhurtaWindow(start: '09:30', end: '10:45', startAt: DateTime(2099, 1, 1, 9, 30), endAt: DateTime(2099, 1, 1, 10, 45), reasons: const [])] : const [], // far ahead: always still to come
      better: dateCheckFull ? [BetterDay(date: day.add(const Duration(days: 1)), rating: 'best')] : const [],
    );
  }

  final chatRequests = <({String conversationId, AskTopic? topic})>[];
  final chatPhotoCalls = <ChatPhoto?>[];
  String? chatAction;
  int chatTopicLeft = 2;
  int? chatTopicSendStatus;
  String? chatSendReason;
  String? chatTopicSendReason;
  int? chatRetryAfterSeconds;
  int? chatTopicRetryAfterSeconds;

  Completer<void>?
      holdChat; // when set, the answer waits for it after its first piece
  int chatDeletes = 0;

  @override
  Stream<ChatEvent> sendChat(
    String conversationId,
    String text, {
    required String lang,
    AskTopic? topic,
    ChatPhoto? photo,
  }) async* {
    chatRequests.add((conversationId: conversationId, topic: topic));
    chatPhotoCalls.add(photo);
    final status = topic == null ? chatSendStatus : chatTopicSendStatus;
    final retryAfter =
        topic == null ? chatRetryAfterSeconds : chatTopicRetryAfterSeconds;
    if (status != null) {
      throw ApiException('status', status: status,
          reason: topic == null ? chatSendReason : chatTopicSendReason,
          retryAfterSeconds: retryAfter);
    }
    chatSent.add(text);
    final answer = 'A calm answer to: $text';
    yield ChatDelta(answer.substring(0, 6));
    if (holdChat != null) await holdChat!.future;
    yield ChatDelta(answer.substring(6));
    chatSaved = [
      ...chatSaved,
      ChatMessage(role: 'user', text: text),
      ChatMessage(role: 'assistant', text: answer),
    ];
    yield ChatDone(
      topic == null ? chatLeft : chatTopicLeft,
      retryAfterSeconds: retryAfter,
      action: chatAction,
    );
  }

  @override
  Future<void> deleteChat(String conversationId) async {
    chatDeletes++;
    chatSaved = [];
  }

  // ---- Dhruv starts chats: null plays today's server, which knows none of this
  List<DhruvFollowup>? followupItems;
  DhruvFrequency? frequency;
  bool frequencyFails = false;
  Completer<void>? holdFrequency;
  int followupLoads = 0, seenCalls = 0;
  int? seenStatus;

  @override
  Future<List<DhruvFollowup>> followups() async {
    followupLoads++;
    return List.of(followupItems ?? (throw ApiException('status', status: 404)));
  }

  @override
  Future<void> dhruvSeen() async {
    seenCalls++;
    if (seenStatus case final status?) throw ApiException('status', status: status);
  }

  @override
  Future<DhruvFrequency?> dhruvFrequency() async {
    if (holdFrequency != null) await holdFrequency!.future;
    if (frequencyFails) throw ApiException('network');
    return frequency;
  }

  @override
  Future<void> setDhruvFrequency(DhruvFrequency value) async {
    log.add('frequency:${value.name}');
    if (frequencyFails) throw ApiException('network');
    frequency = value;
  }

  final chatReports = <Map<String, String?>>[];
  int? reportStatus;

  @override
  Future<void> reportDhruvReply({
    required String reason,
    required String messageText,
    String? note,
    String? conversationId,
  }) async {
    if (reportStatus case final status?) {
      throw ApiException('status', status: status);
    }
    chatReports.add({
      'reason': reason,
      'messageText': messageText,
      'note': note,
      'conversationId': conversationId,
    });
  }

  final planetCardCalls = <(String, DateTime?)>[];
  bool planetCardsFail = false;

  @override
  Future<List<PlanetCard>> planetCards({required String lang, DateTime? date}) async {
    planetCardCalls.add((lang, date));
    if (planetCardsFail) throw ApiException('status', status: 503);
    final j = jsonDecode(fx_planets)
        as Map<String, dynamic>;
    return [
      for (final c in j['cards'] as List)
        PlanetCard.fromJson(planetsLocked && (c as Map<String, dynamic>)['area'] != 'relationships'
            ? {...c, 'locked': true, 'headline': '', 'message': '', 'meaning': null, 'score': 0}
            : c as Map<String, dynamic>)
    ];
  }

  final matchCalls = <String>[];
  final matchSwaps = <bool>[];
  bool matchFails = false;
  bool summaryFails = false;
  String summaryText = 'You fit easily in many ways.';
  int summaryCalls = 0;

  @override
  Future<MatchResult> matchWith(String profileId, {bool swap = false}) async {
    matchCalls.add(profileId);
    matchSwaps.add(swap);
    if (matchFails) throw ApiException('status', status: 503);
    final j = jsonDecode(fx_match)
        as Map<String, dynamic>;
    if (swap) {
      // the same match with the columns swapped
      final a = j['a'], b = j['b'];
      j['a'] = b;
      j['b'] = a;
      for (final p in j['parts'] as List) {
        final pa = (p as Map<String, dynamic>)['a'];
        p['a'] = p['b'];
        p['b'] = pa;
      }
    }
    return MatchResult.fromJson(j);
  }

  @override
  Future<String> matchSummary(String profileId, {required String lang, bool swap = false}) async {
    summaryCalls++;
    if (summaryFails) throw ApiException('status', status: 503);
    return summaryText;
  }

  final chartKindCalls = <(String, String)>[];

  @override
  Future<ChartKindData> chartKind(String profileId, String kind) async {
    chartKindCalls.add((profileId, kind));
    final j = jsonDecode(fx_chart_kinds) as Map<String, dynamic>;
    return ChartKindData.fromJson(j[kind] as Map<String, dynamic>);
  }

  @override
  Future<DailyText> dailyHoroscopeText({required String lang, DateTime? date}) async {
    textCalls.add((lang, date));
    if (holdDailyText != null) await holdDailyText!.future;
    if (dailyTextFails) throw ApiException('status', status: 503);
    return dailyTextLocked ? DailyText('${dailyText.split('.').first}.', locked: true) : DailyText(dailyText);
  }

  List<DailyDay> days = []; // the "For today" cards for the widget
  final dayRequests = <int?>[]; // the place each was asked for

  @override
  Future<List<DailyDay>> dailyDays({int? placeId}) async {
    dayRequests.add(placeId);
    return days;
  }

  @override
  Future<DayCard> myCard({required String lang, DateTime? date, int? placeId}) async {
    log.add('myCard');
    lastPersonalCall = Call(0, lang, date, placeId);
    final j = Map<String, dynamic>.from(_json);
    final sign = profiles.isEmpty ? null : profiles.first.moonSign;
    j['subject'] = {
      'type': 'profile',
      'rashi': sign,
      'rashi_name': sign == null ? null : {'en': moonSigns[sign - 1].en, 'hi': moonSigns[sign - 1].hi},
      'profile_id': 'p1',
    };
    if (windowsLocked) {
      j['windows'] = {'best': [], 'avoid': []};
      j['windows_locked'] = true;
    }
    return DayCard.fromJson(j);
  }

  String? loggedOutPushToken;

  @override
  Future<void> logout({String? pushToken}) async {
    loggedOutPushToken = pushToken;
    log.add('logout');
  }

  @override
  Future<void> deleteAccount() async {
    log.add('delete');
    if (deleteFails) throw ApiException('status', status: 500);
    account = null;
    profiles.clear();
  }

  // place search
  final searches = <String>[];
  final searchCountries = <String?>[]; // the country sent with each search
  bool searchFail = false;
  final similarPlaces = <String, List<Place>>{}; // what is suggested for a misspelled query
  final held = <String,
      Completer<List<Place>>>{}; // queries answered only when the test says so

  @override
  Future<PlaceMatches> searchPlaces(String query, {int limit = 8, String? country}) async {
    searches.add(query);
    searchCountries.add(country);
    if (held.containsKey(query)) return (places: await held[query]!.future, similar: false);
    if (searchFail) throw ApiException('network');
    final q = query.toLowerCase();
    if (similarPlaces[query] case final places?) return (places: places, similar: true);
    return (places: allPlaces.where((p) => p.name.toLowerCase().startsWith(q) || (p.nameHi ?? '').startsWith(query)).toList(), similar: false);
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

final _skyEvents = [
  SkyEvent(id: 'full', kind: 'full_moon', when: DateTime.now().toUtc().add(const Duration(days: 20)), sign: 3, signEn: 'Gemini', signHi: 'मिथुन', house: 2, titleEn: 'Full Moon in Gemini', titleHi: 'मिथुन में पूर्णिमा', meaningEn: 'A Full Moon in Gemini, your 2nd house: things around money, family and speech can feel brighter.', meaningHi: 'मिथुन में पूर्णिमा।'),
  SkyEvent(id: 'venus', kind: 'ingress', planet: 'Venus', when: DateTime.now().toUtc().add(const Duration(days: 3)), sign: 7, signEn: 'Libra', signHi: 'तुला', house: 6, titleEn: 'Venus enters Libra', titleHi: 'शुक्र तुला में प्रवेश करता है', meaningEn: 'Venus moves into Libra, your 6th house.', meaningHi: 'शुक्र तुला में जाता है।'),
  SkyEvent(id: 'merc', kind: 'retrograde', planet: 'Mercury', when: DateTime.now().toUtc().add(const Duration(days: 9)), sign: 9, signEn: 'Sagittarius', signHi: 'धनु', house: 8, titleEn: 'Mercury turns retrograde in Sagittarius', titleHi: 'बुध धनु में वक्री होता है', meaningEn: 'Mercury turns retrograde.', meaningHi: 'बुध वक्री होता है।'),
]..sort((a, b) => a.when.compareTo(b.when));
