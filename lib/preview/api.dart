import 'dart:convert';

import '../core/api/billing.dart';
import '../core/api/chat.dart';
import '../core/api/models.dart';
import '../core/api/muhurta.dart';
import 'data/fixtures.dart';
import 'data/sample_api.dart';
import 'words.dart';

/// PREVIEW ONLY. The app's server, made of sample data: an invented person in Pune, no network at all.
class PreviewApi extends SampleApi {
  PreviewApi({required this.lang}) {
    account = AppUser(
      id: 'preview',
      email: 'meera@example.com',
      name: 'Meera Sharma',
      firstName: 'Meera',
      lastName: 'Sharma',
      dateOfBirth: '1997-03-12',
      onboarded: true,
      language: lang,
      consentVersion: '2026-11',
      homePlace: pune,
    );
    profiles.add(const BirthProfile(id: 'p1', label: 'Me', birthDate: '1997-03-12', birthTime: '07:45', placeName: 'Pune, Maharashtra', moonSign: 4));
    dailyText = lang == 'hi'
        ? 'आज का दिन स्थिर है। एक काम पूरा करें, फिर अगला शुरू करें। शाम को परिवार के साथ समय अच्छा रहेगा।'
        : 'A steady day. Finish one thing before you start the next. The evening is good for time with family.';
    setPremium(false);
  }

  final String lang;

  void setPremium(bool on, {String? plan, DateTime? until, bool trial = false, bool autoRenewing = true}) {
    sub = on
        ? Subscription(premium: true, plan: plan, expiresAt: until, autoRenewing: autoRenewing, trial: trial, source: 'google', provider: 'google')
        : const Subscription(premium: false, provider: 'google');
    windowsLocked = !on;
    lockedAfterDay = on ? null : trialStart.day + 1;
    dailyTextLocked = !on;
    planetsLocked = !on;
    muhurtaLocked = !on;
    dateCheckFull = on;
    chatLeft = on ? 29 : _freeLeft;
  }

  var _freeLeft = 3; // three on the first day, from every screen together
  var firstDay = true;

  /// A later day on the free plan: one question.
  void nextDay() {
    firstDay = false;
    _freeLeft = 1;
  }

  static String _d(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Future<DayCard> myCard({required String lang, DateTime? date, int? placeId}) async => sampleCard(lang, date ?? trialStart, locked: windowsLocked);

  @override
  Future<DayCard> rashiCard({required int rashi, required String lang, DateTime? date, int? placeId}) => myCard(lang: lang, date: date);

  /// A free account's first good day and one more date, as the shipped app shows them.
  @override
  Future<MuhurtaPreview> muhurtaPreview(String task, {int? placeId, String? direction}) async {
    final days = await _open(() => muhurta(task, start: trialStart));
    final good = [for (final d in days) if (d.rating != 'avoid') d];
    return MuhurtaPreview(
      first: good.first,
      second: (date: good[1].date, rating: good[1].rating),
      bestAhead: true,
      moreCount: good.length - 2,
      timezone: 'Asia/Kolkata',
      taraApplied: true,
    );
  }

  Future<T> _open<T>(Future<T> Function() read) async {
    final was = muhurtaLocked;
    muhurtaLocked = false;
    try {
      return await read();
    } finally {
      muhurtaLocked = was;
    }
  }

  var _turn = 0;

  String replyTo(String text) {
    final hi = lang == 'hi';
    if (text.contains('check') || text.contains('देखना')) {
      return hi
          ? 'मीरा, फ़ैसले से पहले तीन बातें देखें: रोज़ का असली काम, हाथ में आने वाला वेतन, और नोटिस अवधि।\n\nधैर्य का ग्रह शनि धीरे बढ़ने वाले काम के पक्ष में है।'
          : 'Meera, check three things before you decide: the daily work, the pay you take home, and the notice period.\n\nSaturn, the planet of patience, favours work you can grow in slowly.';
    }
    if (text.contains('day') || text.contains('दिन')) {
      final d = dm(DateTime(trialStart.year, trialStart.month, trialStart.day + 13), lang);
      return hi
          ? '$d अनुकूल दिखता है। पहली बातचीत सुबह 9:30 से 10:45 के बीच रखें। कागज़ात का ग्रह बुध आपके पक्ष में है।'
          : '$d looks supportive. Keep a first talk between 9:30 and 10:45 in the morning. Mercury, the planet of paperwork, is on your side.';
    }
    final replies = hi
        ? ['झुकाव छोटी शुरुआत की ओर है। पहले एक पन्ने की योजना लिखें। सोच का ग्रह बुध पहले योजना बनाने के पक्ष में है।', 'झुकाव थोड़ा रुकने की ओर है। माँगने से पहले अपने तीन अच्छे काम लिखें। धैर्य का ग्रह शनि तैयारी के पक्ष में है।']
        : ['This leans towards a small start. Write a one-page plan first. Mercury, the planet of thinking, favours a plan before action.', 'This leans towards waiting a little. List three things you did well before you ask. Saturn, the planet of patience, favours preparing well.'];
    return replies[_turn++ % replies.length];
  }

  @override
  Stream<ChatEvent> sendChat(String conversationId, String text, {required String lang, AskTopic? topic, ChatPhoto? photo}) async* {
    chatRequests.add((conversationId: conversationId, topic: topic));
    final reply = replyTo(text);
    if (!sub.premium && _freeLeft > 0) _freeLeft--;
    chatSaved = [...chatSaved, ChatMessage(role: 'user', text: text), ChatMessage(role: 'assistant', text: reply)];
    yield ChatDelta(reply);
    yield ChatDone(sub.premium ? 29 : _freeLeft);
  }
}

/// A day's card for the sample person. A locked (free) card has Rahu Kaal and no good times.
DayCard sampleCard(String lang, DateTime date, {required bool locked}) {
  final hi = lang == 'hi';
  final j = jsonDecode(fx_rashi_card) as Map<String, dynamic>;
  const scores = [4, 4, 3, 4, 3];
  final areas = j['areas'] as List;
  for (var i = 0; i < areas.length; i++) {
    (areas[i] as Map<String, dynamic>)['score'] = scores[i];
  }
  final day = PreviewApi._d(date);
  Map<String, Object?> named(String en, String hindi) => {'en': en, 'hi': hindi};
  Map<String, Object?> daily(String kind, Map<String, Object?> title, Map<String, Object?> note, [String? swatch]) =>
      {'kind': kind, 'title': title, 'note': note, 'value': title, 'swatch': swatch};
  Map<String, Object?> window(String label, String start, String end, [String reason = '']) =>
      {'label': label, 'start': '${day}T$start:00', 'end': '${day}T$end:00', 'reason': reason};
  return DayCard.fromJson({
    ...j,
    'date': day,
    'score': 4,
    'subject': {'type': 'profile', 'rashi': 4, 'rashi_name': named('Cancer', 'कर्क'), 'profile_id': 'p1'},
    'windows': {
      'best': [
        if (!locked) ...[
          window(hi ? 'अमृत' : 'Amrit', '12:39', '14:02', hi ? 'ज़रूरी काम के लिए अच्छा।' : 'Good for important, focused work.'),
          window(hi ? 'लाभ' : 'Labh', '16:48', '18:10'),
        ],
      ],
      'avoid': [window(hi ? 'राहु काल' : 'Rahu Kaal', '11:16', '12:39')],
    },
    'windows_locked': locked,
    'daily_cards': [
      daily('colour', named('Wear white', 'सफ़ेद पहनें'), named('Cream works too', 'क्रीम भी चलेगा'), 'white'),
      daily('food', named('Enjoy something sweet', 'कुछ मीठा खाएँ'), named('Friday favours it', 'शुक्रवार के लिए अच्छा')),
      daily('travel', named('Avoid going west', 'पश्चिम की यात्रा टालें'), named('Or eat curd before leaving', 'या निकलने से पहले दही खाएँ')),
      daily('hair', named('Good day for a haircut', 'बाल कटाने का अच्छा दिन'), named('Friday is favourable', 'शुक्रवार शुभ है')),
    ],
    'for_you': {
      'level': 'good',
      'headline': hi ? 'बातचीत और नए काम के लिए अच्छा दिन।' : 'A good day to talk things through.',
      'reasons': [
        {'good': true, 'text': hi ? 'आज चंद्रमा आपके पक्ष में है।' : 'The Moon supports you today.'},
      ],
      'names': 'Chandra Bala',
    },
  });
}
