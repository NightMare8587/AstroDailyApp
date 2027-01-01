import 'package:intl/intl.dart';

/// Build 26 PREVIEW only: nothing here ships. The words are from the proposal, with the changes noted in the README.

/// The first day of the sample trial: 1 January 2027 in the pictures and tests, the phone's own date in the dummy app.
/// Google Play charges a 7-day trial started on 1 January on 8 January (the server's `expires_at`, which the app
/// already shows), and the reminder goes on day 5.
DateTime trialStart = DateTime(2027, 1, 1);
DateTime get remindOn => DateTime(trialStart.year, trialStart.month, trialStart.day + 4);
DateTime get chargeOn => DateTime(trialStart.year, trialStart.month, trialStart.day + 7);
DateTime get yearlyRenews => DateTime(trialStart.year + 1, trialStart.month, trialStart.day);
DateTime get secondCharge => DateTime(chargeOn.year, chargeOn.month + 1, chargeOn.day);

String dm(DateTime d, String lang) => DateFormat(lang == 'hi' ? 'd MMMM' : 'd MMM', lang).format(d);
String dmy(DateTime d, String lang) => DateFormat(lang == 'hi' ? 'd MMMM y' : 'd MMM y', lang).format(d);

class W {
  const W(this.lang);
  final String lang;
  String _(String en, String hi) => lang == 'hi' ? hi : en;

  // paywall: one message in the title, one quiet line under it
  String get headFirst => _('Ask Dhruv every day', 'हर दिन ध्रुव से पूछें');
  String get subFirst => _('He answers from your birth chart.', 'वे आपकी कुंडली देखकर जवाब देते हैं।');
  String get headBestTime => _('See your best time today', 'आज का सही समय देखें');
  String get subBestTime => _('Get a reminder before it starts.', 'शुरू होने से पहले रिमाइंडर पाएँ।');
  String get headDates => _('See your good days ahead', 'आगे के अच्छे दिन देखें');
  String get subDates => _('From the calendar for your city.', 'आपके शहर के पंचांग से।');
  String get headTrial => _('How your trial works', 'आपका ट्रायल ऐसे चलता है');
  String get headYearPlan => _('How the yearly plan works', 'सालाना प्लान ऐसे चलता है');
  String get noTrialYearly => _('No free trial on the yearly plan.', 'सालाना प्लान में मुफ़्त ट्रायल नहीं।');
  /// One quiet line for what the title and the piece above it have not said.
  String alsoLine(String source) => source == 'best_time'
      ? _('Also up to 30 questions a day to Dhruv, and good dates.', 'साथ में ध्रुव से दिन में 30 सवाल, और अच्छी तारीखें।')
      : _('Plus your best time daily, and good dates.', 'हर दिन का सही समय और अच्छी तारीखें भी मिलती हैं।');
  String get example => _('Example', 'उदाहरण');
  String get mute => _('Turn sound off', 'आवाज़ बंद करें');
  String get unmute => _('Turn sound on', 'आवाज़ चालू करें');
  String get pieceQuestion => _('Should I take this job offer?', 'क्या मुझे यह नौकरी लेनी चाहिए?');
  String get pieceAnswer => _('It leans towards going slowly. Get the role and pay in writing first. Mercury, the paperwork planet, is strong for you.',
      'झुकाव धीरे चलने की ओर है। पहले काम और वेतन लिखित में माँग लें। कागज़ात का ग्रह बुध आपके लिए मज़बूत है।');
  String get pieceBestTitle => _('Your best time today', 'आज का आपका सही समय');
  String get pieceRahu => _('Rahu Kaal 11:16–12:39', 'राहु काल 11:16–12:39');
  String get subTrial => _('30 Dhruv questions a day, your best time and good dates.', 'दिन में 30 सवाल, सही समय और अच्छी तारीखें।');

  List<String> get benefits => [
        _('Up to 30 questions a day to Dhruv', 'ध्रुव से दिन में 30 सवाल तक'),
        _('Today’s best time, with a reminder', 'आज का सही समय, रिमाइंडर के साथ'),
        _('Good dates and your full chart reading', 'अच्छी तारीखें और पूरी कुंडली'),
      ];

  /// Three lines at most, and never the one the title or the line under it already says.
  List<String> benefitsFor(String source) => switch (source) {
        'best_time' => [benefits[0], benefits[2]],
        'ask_limit' => [benefits[1], benefits[2]],
        'muhurta' || 'calendar' || 'day' || 'calendar_day' || 'today_day' || 'week_day' || 'date_check' || 'week' => [
            benefits[0],
            benefits[1],
            _('Your full chart reading', 'आपकी पूरी कुंडली की व्याख्या'),
          ],
        _ => benefits,
      };

  String get monthly => _('Monthly', 'मासिक');
  String get yearly => _('Yearly', 'सालाना');
  String get aMonth => _('a month', 'हर महीने');
  String get aYear => _('a year', 'हर साल');
  String get sevenFree => _('7 days free', '7 दिन मुफ़्त');
  String get noTrial => _('No free trial', 'मुफ़्त ट्रायल नहीं');

  String get today => _('Today', 'आज');
  String get offerMonthly => _('₹299 a month after 7 free days', '7 मुफ़्त दिन के बाद ₹299 महीना');
  String get firstCharge => _('First charge on ${dmy(chargeOn, lang)}.', 'पहली कटौती ${dmy(chargeOn, lang)} को।');
  String get offerYearly => _('₹1,299 a year. No free trial.', '₹1,299 साल। मुफ़्त ट्रायल नहीं।');
  String get seeYearly => _('See yearly plan', 'सालाना प्लान देखें');
  String get seeMonthly => _('See monthly plan', 'महीने वाला प्लान देखें');
  String get monthlyPrice => _('₹299 a month', '₹299 महीना');
  String get yearlyPrice => _('₹1,299 a year', '₹1,299 साल');
  String get zeroToday => _('₹0 today. First charge on ${dmy(chargeOn, lang)}.', 'आज ₹0। पहली कटौती ${dmy(chargeOn, lang)} को।');
  String get paidToday => _('Charged today. Renews on ${dmy(yearlyRenews, lang)}.', 'आज कटेगा। ${dmy(yearlyRenews, lang)} को नवीनीकरण।');
  String get stepOpens => _('Everything opens. You pay ₹0.', 'सब कुछ खुलता है। आप ₹0 देते हैं।');
  String get stepRemind => _('We remind you.', 'हम आपको याद दिलाते हैं।');
  String get stepCharge => _('First payment. To stop it, cancel before this in Google Play, under Subscriptions.',
      'पहला भुगतान। रोकने के लिए इससे पहले Google Play के सब्सक्रिप्शन में रद्द करें।');
  String get stepPayYear => _('You pay for one year. Everything opens.', 'एक साल का भुगतान। सब कुछ खुलता है।');
  String get stepRenew => _('It renews, unless you cancel before this.', 'इससे पहले रद्द न करें तो नवीनीकरण होगा।');
  String get startTrial => _('Start 7 free days', '7 दिन मुफ़्त शुरू करें');
  String get payYear => _('Pay ₹1,299', '₹1,299 का भुगतान करें');
  String get optionalLine => _('Premium is optional.', 'प्रीमियम लेना ज़रूरी नहीं है।');
  String get smallMonthly => _('We remind you on ${dm(remindOn, lang)}. Renews every month until you cancel in Google Play, under Subscriptions.',
      'हम ${dm(remindOn, lang)} को याद दिलाएँगे। Google Play के सब्सक्रिप्शन में रद्द करने तक हर महीने नवीनीकरण।');
  String get smallYearly => _('Renews every year until you cancel in Google Play, under Subscriptions.',
      'Google Play के सब्सक्रिप्शन में रद्द करने तक हर साल नवीनीकरण।');
  String get smallTrialStory => _('Renews every month.', 'हर महीने नवीनीकरण।');
  String get smallTrialStoryYear => _('Cancel any time in Google Play, under Subscriptions.', 'Google Play के सब्सक्रिप्शन में कभी भी रद्द करें।');

  // first answer
  String get moreDates => _('See my other dates', 'मेरी बाकी तारीखें देखें');
  String get askNext => _('Ask Dhruv next', 'ध्रुव से आगे पूछें');
  List<String> get followUps => lang == 'hi'
      ? ['हाँ कहने से पहले मुझे क्या देखना चाहिए?', 'जुड़ने के लिए कौन सा दिन अच्छा है?']
      : ['What should I check before I say yes?', 'Which day is best to join?'];

  // today
  String get seeBestTime => _('See it with Premium', 'प्रीमियम में देखें');

  // limit card
  String limitTitle({required bool firstDay}) => firstDay
      ? _('You have used your 3 free questions today', 'आज के आपके 3 मुफ़्त सवाल हो गए')
      : _('You have used today’s free question', 'आज का मुफ़्त सवाल हो गया');
  String get limitNext => _('Your next free question is tomorrow.', 'अगला मुफ़्त सवाल कल मिलेगा।');
  String get seePremium => _('See Premium', 'प्रीमियम देखें');

  // Me and the reminder
  String get trialTitle => _('Premium · free trial', 'प्रीमियम · मुफ़्त ट्रायल');
  String get willCharge => _('₹299 will be charged on ${dmy(chargeOn, lang)} unless you cancel.',
      '${dmy(chargeOn, lang)} को ₹299 कटेंगे, अगर आप रद्द न करें।');
  String get manage => _('Manage or cancel subscription', 'सब्सक्रिप्शन देखें या रद्द करें');
  String get noteTitle => _('Your free trial ends in 3 days', 'आपका मुफ़्त ट्रायल 3 दिन में खत्म होगा');
  String get noteBody => _('₹299 a month starts on ${dm(chargeOn, lang)}. To stop it, cancel in Google Play before then.',
      '${dm(chargeOn, lang)} से ₹299 हर महीने कटेंगे। रोकने के लिए उससे पहले Google Play में रद्द करें।');

  // other paywall headlines
  String get headLimit => _('Ask Dhruv more today', 'आज ध्रुव से और पूछें');
  String get subLimit => _('Up to 30 questions a day.', 'दिन में 30 सवाल तक पूछें।');
  String get headReading => _('Read your whole chart', 'अपनी पूरी कुंडली पढ़ें');
  String get subReading => _('All of it, in plain words.', 'पूरी कुंडली, आसान शब्दों में।');
  String get headExtra => _('This is part of Premium', 'यह प्रीमियम में है');
  String get subExtra => _('Start Premium to open it.', 'इसे खोलने के लिए प्रीमियम लें।');

  // fake purchase
  String get fakeTitle => _('Preview: no payment', 'प्रीव्यू: कोई भुगतान नहीं');
  String get fakeBody => _('In the real app Google Play opens here. Nothing is charged.', 'असली ऐप में यहाँ Google Play खुलता है। कोई पैसा नहीं कटेगा।');
  String get back => _('Back', 'वापस');
  String get continueWord => _('Continue', 'आगे बढ़ें');

  // Me
  String get premiumMonthly => _('Premium · monthly', 'प्रीमियम · मासिक');
  String get premiumYearly => _('Premium · yearly', 'प्रीमियम · सालाना');
  String cancelled(DateTime until) => _('Cancelled. Premium stays until ${dmy(until, lang)}. You will not be charged.',
      'रद्द हो गया। ${dmy(until, lang)} तक प्रीमियम चलेगा। कोई पैसा नहीं कटेगा।');
  String nextMonthly(DateTime on) => _('₹299 will be charged on ${dmy(on, lang)} unless you cancel.', '${dmy(on, lang)} को ₹299 कटेंगे, अगर आप रद्द न करें।');
  String get nextYearly => _('₹1,299 paid. Renews on ${dmy(yearlyRenews, lang)} unless you cancel.',
      '₹1,299 का भुगतान हुआ। रद्द न करने पर ${dmy(yearlyRenews, lang)} को नवीनीकरण।');
  String get playSheet => _('Google Play · preview only', 'Google Play · सिर्फ़ प्रीव्यू');
  String get cancelSub => _('Cancel subscription', 'सब्सक्रिप्शन रद्द करें');
  String get resub => _('Restore subscription', 'सब्सक्रिप्शन दोबारा चालू करें');
  String get close => _('Close', 'बंद करें');

  // trial-ad, not paying
  String get seeChart => _('See my birth chart', 'मेरी कुंडली देखें');
  String get chartTitle => _('Your birth chart', 'आपकी कुंडली');
}
