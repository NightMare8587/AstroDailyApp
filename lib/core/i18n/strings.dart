/// English and Hindi UI text. Keep both languages complete: a missing Hindi key falls back to English
/// and a test fails, so nothing ships half translated.
class Strings {
  const Strings(this.lang);
  final String lang; // 'en' or 'hi'

  bool get isHindi => lang == 'hi';

  String _t(String key) => (_all[lang]?[key] ?? _all['en']![key]!);

  String get today => _t('today');
  String get tomorrow => _t('tomorrow');
  String get chart => _t('chart');
  String get ask => _t('ask');
  String get me => _t('me');
  String get outOf5 => _t('outOf5');
  String get suitsToday => _t('suitsToday');
  String get goEasyOn => _t('goEasyOn');
  String get goodTime => _t('goodTime');
  String get goEasyTime => _t('goEasyTime');
  String get panchang => _t('panchang');
  String get tithi => _t('tithi');
  String get nakshatra => _t('nakshatra');
  String get yoga => _t('yoga');
  String get chooseMoonSign => _t('chooseMoonSign');
  String get moonSignHelp => _t('moonSignHelp');
  String get moonSign => _t('moonSign');
  String get language => _t('language');
  String get retry => _t('retry');
  String get loadError => _t('loadError');
  String get signInNeeded => _t('signInNeeded');
  String get comingSoon => _t('comingSoon');
  String get chartSoon => _t('chartSoon');
  String get askSoon => _t('askSoon');
  String get about => _t('about');
  String get englishWording => _t('englishWording');
  String get theme => _t('theme');

  static const supported = ['en', 'hi'];

  static const Map<String, Map<String, String>> _all = {
    'en': {
      'today': 'Today',
      'tomorrow': 'Tomorrow',
      'chart': 'Chart',
      'ask': 'Ask',
      'me': 'Me',
      'outOf5': 'OUT OF 5',
      'suitsToday': 'Suits today',
      'goEasyOn': 'Go easy on',
      'goodTime': 'Good time',
      'goEasyTime': 'Go easy',
      'panchang': 'Panchang',
      'tithi': 'Tithi',
      'nakshatra': 'Nakshatra',
      'yoga': 'Yoga',
      'chooseMoonSign': 'Choose your Moon sign',
      'moonSignHelp': 'Your Moon sign (rashi) shapes your daily guidance. You can change it any time.',
      'moonSign': 'Moon sign',
      'language': 'Language',
      'retry': 'Try again',
      'loadError': 'Could not load today. Check your connection and try again.',
      'signInNeeded': 'Sign in to continue',
      'comingSoon': 'Coming soon',
      'chartSoon': 'Your birth chart will appear here once you add your birth details.',
      'askSoon': 'Ask the guide about your day and chart. Sign-in comes first.',
      'about': 'For reflection only. Not medical, legal or financial advice.',
      'englishWording': 'Some lines are shown in English for now.',
      'theme': 'Night',
    },
    'hi': {
      'today': 'आज',
      'tomorrow': 'कल',
      'chart': 'कुंडली',
      'ask': 'पूछें',
      'me': 'मैं',
      'outOf5': '5 में से',
      'suitsToday': 'आज उपयुक्त',
      'goEasyOn': 'थोड़ा संभलकर',
      'goodTime': 'शुभ समय',
      'goEasyTime': 'संभलकर',
      'panchang': 'पंचांग',
      'tithi': 'तिथि',
      'nakshatra': 'नक्षत्र',
      'yoga': 'योग',
      'chooseMoonSign': 'अपनी चंद्र राशि चुनें',
      'moonSignHelp': 'आपकी चंद्र राशि आपके दैनिक मार्गदर्शन का आधार है। इसे कभी भी बदल सकते हैं।',
      'moonSign': 'चंद्र राशि',
      'language': 'भाषा',
      'retry': 'फिर कोशिश करें',
      'loadError': 'आज का दिन लोड नहीं हो सका। कनेक्शन जाँचकर फिर कोशिश करें।',
      'signInNeeded': 'आगे बढ़ने के लिए साइन इन करें',
      'comingSoon': 'जल्द आ रहा है',
      'chartSoon': 'जन्म विवरण जोड़ने के बाद आपकी कुंडली यहाँ दिखेगी।',
      'askSoon': 'अपने दिन और कुंडली के बारे में गाइड से पूछें। पहले साइन इन करना होगा।',
      'about': 'यह केवल चिंतन के लिए है। यह चिकित्सा, कानूनी या वित्तीय सलाह नहीं है।',
      'englishWording': 'कुछ पंक्तियाँ अभी अंग्रेज़ी में दिखाई गई हैं।',
      'theme': 'रात्रि',
    },
  };

  /// For tests: every key present in English must be present in Hindi.
  static List<String> missingHindiKeys() =>
      _all['en']!.keys.where((k) => !_all['hi']!.containsKey(k)).toList();
}
