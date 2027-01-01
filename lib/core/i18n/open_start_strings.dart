import 'strings.dart';

extension OpenStartStrings on Strings {
  String _pick(String en, String hi) => lang == 'hi' ? hi : en;

  (String, String) offerHeadline(String source) => switch (source) {
    'ask_limit' => (
      _pick('Ask Dhruv more today', 'आज ध्रुव से और पूछें'),
      _pick('Up to 30 questions a day.', 'दिन में 30 सवाल तक पूछें।'),
    ),
    'best_time' => (
      _pick('See your best time today', 'आज का सही समय देखें'),
      _pick(
        'Get a reminder before it starts.',
        'शुरू होने से पहले रिमाइंडर पाएँ।',
      ),
    ),
    'muhurta' ||
    'calendar' ||
    'day' ||
    'calendar_day' ||
    'today_day' ||
    'week_day' ||
    'date_check' ||
    'date_check_task' ||
    'date_check_full' ||
    'week' => (
      _pick('See your good days ahead', 'आगे के अच्छे दिन देखें'),
      _pick('From the calendar for your city.', 'आपके शहर के पंचांग से।'),
    ),
    'horoscope' => (
      _pick('Read your full horoscope for today', 'आज का पूरा राशिफल पढ़ें'),
      _pick(
        'See the rest of your personal reading.',
        'अपने राशिफल का बाकी हिस्सा पढ़ें।',
      ),
    ),
    'horoscope_tomorrow' => (
      _pick('Read your full horoscope for tomorrow', 'कल का पूरा राशिफल पढ़ें'),
      _pick(
        'See the rest of your personal reading.',
        'अपने राशिफल का बाकी हिस्सा पढ़ें।',
      ),
    ),
    'planet_story' => (
      _pick('See all 5 planets today', 'आज के पाँचों ग्रह देखें'),
      _pick(
        'See how each one shapes your day.',
        'जानें, आज हर ग्रह का आप पर क्या असर है।',
      ),
    ),
    'area_relationships' => (
      _pick('See your love score today', 'आज रिश्तों का स्कोर देखें'),
      _pick(
        'Read what today looks like for your relationships.',
        'जानें, रिश्तों के लिए आज का दिन कैसा है।',
      ),
    ),
    'area_health' => (
      _pick('See your health score today', 'आज सेहत का स्कोर देखें'),
      _pick(
        'Read what today looks like for your wellbeing.',
        'जानें, सेहत के लिहाज़ से आज का दिन कैसा है।',
      ),
    ),
    'area_mind' => (
      _pick('See your mind score today', 'आज मन का स्कोर देखें'),
      _pick(
        'Read what today looks like for your mood and focus.',
        'जानें, मन और एकाग्रता के लिए आज का दिन कैसा है।',
      ),
    ),
    'area' || 'area_career' || 'area_money' => (
      _pick('See all your scores today', 'आज के सभी स्कोर देखें'),
      _pick(
        'See how today looks across different areas of your life.',
        'जानें, ज़िंदगी के अलग-अलग पहलुओं के लिए आज का दिन कैसा है।',
      ),
    ),
    'chart_meaning' => (
      _pick('Read what your chart means', 'समझें, आपकी कुंडली क्या कहती है'),
      _pick(
        'See what this placement can mean for you.',
        'जानें, कुंडली में इस स्थिति का आपके लिए क्या मतलब है।',
      ),
    ),
    'chart_premium' ||
    'chart_scheme' ||
    'chart_profile' ||
    'chart_navamsa' ||
    'chart_saptamsa' ||
    'chart_dashamsa' ||
    'chart_readings' ||
    'yogas' ||
    'dasha' => (
      _pick('Read your whole chart', 'अपनी पूरी कुंडली पढ़ें'),
      _pick('All of it, in plain words.', 'पूरी कुंडली, आसान शब्दों में।'),
    ),
    'ask_voice' || 'sound_track' || 'solar' => (
      _pick('This is part of Premium', 'यह प्रीमियम में है'),
      _pick('Start Premium to open it.', 'इसे खोलने के लिए प्रीमियम लें।'),
    ),
    _ => (
      _pick('Ask Dhruv every day', 'हर दिन ध्रुव से पूछें'),
      _pick(
        'Your chart, best time and good dates.',
        'आपकी कुंडली, सही समय और अच्छी तारीखें।',
      ),
    ),
  };

  String get clipExample => _pick('Example', 'उदाहरण');
  String get subscribeMonthly => _pick('Subscribe', 'सब्सक्राइब करें');
  String startFreeDays(int days) =>
      _pick('Start $days free days', '$days दिन मुफ़्त शुरू करें');
  String monthlyOfferTerms(String price, {int? days}) {
    final cost = days == null
        ? _pick('$price a month.', 'हर महीने $price।')
        : _pick(
            '$days days free, then $price a month.',
            '$days दिन मुफ़्त, फिर हर महीने $price।',
          );
    return '$cost ${_pick('Cancel anytime in Google Play.', 'Google Play में कभी भी रद्द करें।')}';
  }

  String get premiumAccountTitle => _pick('Premium', 'प्रीमियम');
  String get manageSubscription =>
      _pick('Manage subscription', 'सब्सक्रिप्शन मैनेज करें');
  String trialCharge(String price, String date) =>
      _pick('$price a month from $date', '$date से हर महीने $price');
  String get askDhruvNext => _pick('Ask Dhruv next', 'ध्रुव से आगे पूछें');
  String get skipToToday => _pick('Go to Today', 'आज पर जाएँ');
  String moreGoodDates(int count) => _pick(
    count == 1 ? '1 more good day' : '$count more good days',
    '$count और अच्छे दिन',
  );
  List<String> decisionFollowUps(String choice) => switch (choice) {
    'job' => [
      _pick(
        'What should I check before I say yes?',
        'हाँ कहने से पहले मुझे क्या देखना चाहिए?',
      ),
      _pick(
        'Which day is best to join?',
        'काम शुरू करने के लिए कौन सा दिन अच्छा है?',
      ),
    ],
    _ => [
      _pick(
        'What should I keep in mind before deciding?',
        'फ़ैसला लेने से पहले मुझे किन बातों का ध्यान रखना चाहिए?',
      ),
      _pick(
        'When would be a good time to take the next step?',
        'अगला कदम उठाने का अच्छा समय कब होगा?',
      ),
    ],
  };

  String get seeBestTimeWithPremium =>
      _pick('See it with Premium', 'प्रीमियम में देखें');
  String get rahuKaalLabel => _pick('Rahu Kaal', 'राहु काल');
  String get limitFirstDay => _pick(
    'You have used your 3 free questions today',
    'आज के आपके 3 मुफ़्त सवाल पूरे हो गए',
  );
  String get limitDaily => _pick(
    'You have used today’s free question',
    'आज का मुफ़्त सवाल पूरा हो गया',
  );
  String nextFreeQuestion(String time) => _pick(
    'Your next free question opens at $time.',
    'अगला मुफ़्त सवाल $time से पूछ सकेंगे।',
  );
  String get nextFreeQuestionTomorrow => _pick(
    'Your next free question is tomorrow.',
    'अगला मुफ़्त सवाल कल पूछ सकेंगे।',
  );
  String get horoscopeHint =>
      _pick('Read the rest of today', 'आज का पूरा राशिफल पढ़ें');
  String get planetsHint =>
      _pick('See all 5 planets today', 'आज के पाँचों ग्रह देखें');
  String get birthChartHint =>
      _pick('Read your full chart', 'अपनी पूरी कुंडली पढ़ें');
  String yogasHint(int count) => _pick(
    count == 1 ? 'Read 1 more yoga' : 'Read $count more yogas',
    '$count और योग पढ़ें',
  );
  String get dashaHint =>
      _pick('See what your next periods bring', 'आने वाली दशाओं का फल देखें');
  String get weekHint =>
      _pick('See your score for the days ahead', 'आगे के दिनों का स्कोर देखें');
  String get goodTimingsHint =>
      _pick('See more good days for this', 'इसके लिए और अच्छे दिन देखें');
  String get dateCheckHint => _pick(
    'See the best time and better days',
    'सबसे अच्छा समय और बेहतर दिन देखें',
  );
  String get solarHint =>
      _pick('See the sky on another date', 'किसी और दिन का आकाश देखें');
  String get soundsHint => _pick('Play all sounds', 'सभी ध्वनियाँ सुनें');
  String familyChartHint(String name) =>
      _pick('See $name’s chart', '$name की कुंडली देखें');
}
