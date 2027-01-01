import 'strings.dart';

const _weekdaysEn = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _weekdaysHi = [
  'सोमवार',
  'मंगलवार',
  'बुधवार',
  'गुरुवार',
  'शुक्रवार',
  'शनिवार',
  'रविवार',
];

extension OpenStartStrings on Strings {
  String _pick(String en, String hi) => lang == 'hi' ? hi : en;

  String _weekday(DateTime date) =>
      (lang == 'hi' ? _weekdaysHi : _weekdaysEn)[date.weekday - 1];

  (String, String) offerHeadline(
    String source, {
    DateTime? date,
    String? subject,
  }) => switch (source) {
    'ask_limit' => (
      _pick('Ask Dhruv more today', 'आज ध्रुव से और सवाल पूछें'),
      '', // Premium has no daily limit; no words given to replace the old line
    ),
    'best_time' => (
      date != null // today's good times are over, so the card shows tomorrow
          ? _pick('See your best time tomorrow', 'कल का शुभ समय देखें')
          : _pick('See your best time today', 'आज का शुभ समय देखें'),
      _pick(
        'Get a reminder before it begins.',
        'शुभ समय शुरू होने से पहले याद दिलाएँगे।',
      ),
    ),
    'day' ||
    'calendar_day' ||
    'today_day' ||
    'week_day' => (
      _pick(
        date == null ? 'See that day’s forecast' : '${_weekday(date)}’s forecast',
        date == null ? 'उस दिन का राशिफल देखें' : '${_weekday(date)} का राशिफल देखें',
      ),
      _pick(
        'Get the forecast and good times for your city.',
        'अपने शहर का राशिफल और शुभ समय देखें।',
      ),
    ),
    'week' => (
      _pick('See your next seven days', 'अगले 7 दिनों की झलक देखें'),
      _pick(
        'See when to plan ahead or take it slow.',
        'जानें, कब आगे की योजना बनाएँ और कब धीरे चलें।',
      ),
    ),
    'muhurta' => (
      _pick('Find a good time', 'शुभ मुहूर्त देखें'),
      _pick(
        'See timings for puja, travel or a purchase.',
        'पूजा, यात्रा या खरीदारी के लिए शुभ समय देखें।',
      ),
    ),
    'calendar' => (
      _pick('See every day’s good score', 'हर दिन का शुभ स्कोर देखें'),
      _pick(
        'Get the full month’s scores and good times for your city.',
        'अपने शहर के पूरे महीने का स्कोर और शुभ समय देखें।',
      ),
    ),
    'date_check' => (
      _pick(
        'Check if a date suits your plan',
        'देखें, तारीख आपके काम के लिए ठीक है क्या',
      ),
      _pick(
        'See the verdict, best times and better days.',
        'तारीख का फ़ैसला, शुभ समय और बेहतर दिन देखें।',
      ),
    ),
    'date_check_task' => (
      _pick('Check this date for your activity', 'इस काम के लिए यह तारीख जाँचें'),
      _pick(
        'See best times and better days for this task.',
        'इस काम के लिए शुभ समय और बेहतर दिन देखें।',
      ),
    ),
    'date_check_full' => (
      _pick('See the full date check', 'पूरी तारीख जाँच देखें'),
      _pick(
        'Get all the reasons, best times and better days.',
        'सारे कारण, शुभ समय और बेहतर दिन देखें।',
      ),
    ),
    'horoscope' => (
      _pick('Read today’s full horoscope', 'आज का पूरा राशिफल पढ़ें'),
      _pick(
        'Continue your reading for today.',
        'आज का अपना राशिफल आगे पढ़ें।',
      ),
    ),
    'horoscope_tomorrow' => (
      _pick('Read tomorrow’s full horoscope', 'कल का पूरा राशिफल पढ़ें'),
      _pick(
        'Continue your reading for tomorrow.',
        'कल का अपना राशिफल आगे पढ़ें।',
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
      date != null
          ? _pick('See today’s love outlook', 'आज प्रेम संबंधों के संकेत देखें')
          : _pick('Talk it out today, or give it time?', 'आज बात करें या थोड़ा समय दें?'),
      _pick(
        'Get today’s reading for relationships.',
        'आज रिश्तों के लिए संकेत पढ़ें।',
      ),
    ),
    'area_health' => (
      date != null
          ? _pick('See today’s wellbeing reading', 'आज अपनी सेहत से जुड़े संकेत देखें')
          : _pick('Do more today, or rest?', 'आज ज़्यादा करें या आराम?'),
      _pick(
        'A reflection on rest and energy.',
        'आराम और ऊर्जा पर आज का चिंतन।',
      ),
    ),
    'area_mind' => (
      date != null
          ? _pick('See today’s mindset reading', 'आज मन से जुड़े संकेत देखें')
          : _pick('Learn something new, or slow down?', 'आज कुछ नया सीखें या थोड़ा ठहरें?'),
      _pick(
        'A daily reflection on focus and mood.',
        'मन और एकाग्रता पर आज का चिंतन।',
      ),
    ),
    'area_career' => (
      _pick('See today’s career reading', 'आज करियर से जुड़े संकेत देखें'),
      _pick(
        'Read today’s guidance for work.',
        'काम के लिए आज का मार्गदर्शन पढ़ें।',
      ),
    ),
    'area_money' => (
      _pick('See today’s money reading', 'आज पैसों से जुड़े संकेत देखें'),
      _pick(
        'Read today’s guidance for money.',
        'पैसों के लिए आज का मार्गदर्शन पढ़ें।',
      ),
    ),
    'area' => (
      _pick('See all five area readings', 'पाँचों क्षेत्रों के संकेत देखें'),
      _pick(
        'Get today’s reading for every area of life.',
        'जीवन के हर क्षेत्र के लिए आज का राशिफल पढ़ें।',
      ),
    ),
    'chart_meaning' => (
      _pick(
        subject == null ? 'Read what your chart means' : 'What $subject means for you',
        subject == null
            ? 'समझें, आपकी कुंडली क्या कहती है'
            : '$subject का आपके लिए क्या मतलब है?',
      ),
      _pick(
        'See what this placement means in your birth chart.',
        'जानें, आपकी कुंडली में इस स्थिति का क्या मतलब है।',
      ),
    ),
    'chart_premium' => (
      _pick('Read your full birth chart', 'अपनी पूरी जन्म कुंडली पढ़ें'),
      _pick(
        'See every planet, house and reading in your chart.',
        'अपनी कुंडली के हर ग्रह, भाव और व्याख्या देखें।',
      ),
    ),
    'chart_profile' => (
      _pick(
        subject == null ? 'See this person’s full chart' : 'See $subject’s full chart',
        subject == null ? 'इस व्यक्ति की पूरी कुंडली देखें' : '$subject की पूरी कुंडली देखें',
      ),
      _pick(
        'Read every planet and house in this birth chart.',
        'इस जन्म कुंडली के हर ग्रह और भाव पढ़ें।',
      ),
    ),
    'chart_scheme' => (
      _pick('See every chart style', 'कुंडली के सभी रूप देखें'),
      _pick(
        'Open all divisional charts and styles.',
        'सभी वर्ग कुंडलियाँ और शैलियाँ खोलें।',
      ),
    ),
    'chart_navamsa' => (
      _pick('See your navamsa chart', 'अपनी नवांश कुंडली देखें'),
      _pick(
        'Read your D9 chart with every planet and house.',
        'हर ग्रह और भाव के साथ अपनी D9 नवांश कुंडली पढ़ें।',
      ),
    ),
    'chart_saptamsa' => (
      _pick('See your saptamsa chart', 'अपनी सप्तांश कुंडली देखें'),
      _pick(
        'Read your D7 chart with every planet and house.',
        'हर ग्रह और भाव के साथ अपनी D7 सप्तांश कुंडली पढ़ें।',
      ),
    ),
    'chart_dashamsa' => (
      _pick('See your dashamsa chart', 'अपनी दशांश कुंडली देखें'),
      _pick(
        'Read your D10 chart with every planet and house.',
        'हर ग्रह और भाव के साथ अपनी D10 दशांश कुंडली पढ़ें।',
      ),
    ),
    'chart_readings' => (
      _pick('Read every planet’s placement', 'हर ग्रह की पूरी व्याख्या पढ़ें'),
      _pick(
        'See the full readings for all planets in this chart.',
        'इस कुंडली के सभी ग्रहों की पूरी व्याख्या देखें।',
      ),
    ),
    'yogas' => (
      _pick('Read all your yogas', 'अपने सभी योग पढ़ें'),
      _pick(
        'See every yoga and dosha in your chart.',
        'अपनी कुंडली के हर योग और दोष देखें।',
      ),
    ),
    'dasha' => (
      _pick(
        subject == null ? 'Understand your dasha' : 'Understand your $subject dasha',
        subject == null ? 'अपनी दशा को समझें' : 'अपनी $subject दशा को समझें',
      ),
      _pick(
        'Read what this period means for you.',
        'जानें, इस दशा का आपके लिए क्या मतलब है।',
      ),
    ),
    'ask_voice' => (
      _pick('Listen to Dhruv’s replies', 'ध्रुव के जवाब सुनें'),
      _pick(
        'Hear each reply read aloud with Premium.',
        'प्रीमियम में हर जवाब आवाज़ में सुनें।',
      ),
    ),
    'sound_track' => (
      _pick('Play every calming sound', 'हर शांत धुन सुनें'),
      _pick(
        'Open all sleep, focus and calm tracks with Premium.',
        'प्रीमियम में नींद, एकाग्रता और शांति की हर धुन खोलें।',
      ),
    ),
    'solar' => (
      _pick('See the sky on any date', 'किसी भी दिन का आकाश देखें'),
      _pick(
        'Open the 3D sky for any day with Premium.',
        'प्रीमियम में किसी भी दिन का 3D आकाश देखें।',
      ),
    ),
    _ => (
      _pick('Ask Dhruv every day', 'हर दिन ध्रुव से पूछें'),
      _pick(
        'Your chart, best time and good dates.',
        'आपकी कुंडली, शुभ समय और शुभ तारीखें।',
      ),
    ),
  };

  String get clipExample => _pick('Example', 'उदाहरण');
  String get subscribeMonthly => _pick('Subscribe', 'सब्सक्राइब करें');
  String startFreeDays(int days) =>
      _pick('Start $days free days', '$days दिन मुफ़्त शुरू करें');
  String monthlyOfferTerms(String price, {int? days, bool yearly = false}) {
    final periodEn = yearly ? 'every year' : 'every month';
    final periodHi = yearly ? 'हर साल' : 'हर महीने';
    final cost = days == null
        ? _pick('$price $periodEn.', '$periodHi $price।')
        : _pick(
            '$days days free, then $price $periodEn.',
            '$days दिन मुफ़्त, फिर $periodHi $price।',
          );
    return '$cost ${_pick('Cancel anytime in Google Play.', 'Google Play में कभी भी रद्द करें।')}';
  }

  String get premiumAccountTitle => _pick('Premium', 'प्रीमियम');
  String get manageSubscription =>
      _pick('Manage subscription', 'सब्सक्रिप्शन मैनेज करें');
  String trialCharge(String price, String date) =>
      _pick('$price a month from $date', '$date से हर महीने $price');
  String planStartsOn(String date) =>
      _pick('Your plan starts on $date', 'आपका प्लान $date से शुरू होगा।');
  String premiumUntil(String date) =>
      _pick('Premium until $date', 'प्रीमियम $date तक चलेगा।');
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
      _pick('See it with Premium', 'प्रीमियम में शुभ समय देखें');
  String get rahuKaalLabel => _pick('Rahu Kaal', 'राहु काल');
  String get limitFirstDay => _pick(
    '3 free questions used today',
    'आज के 3 मुफ़्त सवाल पूरे हुए।',
  );
  String get limitDaily => _pick(
    'Today’s free question is used',
    'आज का मुफ़्त सवाल पूरा हो गया।',
  );
  String nextFreeQuestion(String time) => _pick(
    'Ask again at $time.',
    '$time के बाद फिर मुफ़्त सवाल पूछ सकते हैं।',
  );
  String get nextFreeQuestionTomorrow => _pick(
    'Ask again tomorrow.',
    'कल फिर मुफ़्त सवाल पूछ सकते हैं।',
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
