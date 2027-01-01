import 'package:intl/intl.dart';

/// Build 26 PREVIEW only: nothing here ships. The words are from the proposal, with the changes noted in the README.

/// The first day of the sample trial: 1 January 2027 in the pictures and tests, the phone's own date in the dummy app.
/// Google Play charges a 7-day trial started on 1 January on 8 January (the server's `expires_at`, which the app
/// already shows), and the reminder goes on day 5.
DateTime trialStart = DateTime(2027, 1, 1);
DateTime get remindOn => DateTime(trialStart.year, trialStart.month, trialStart.day + 4);
DateTime get chargeOn => DateTime(trialStart.year, trialStart.month, trialStart.day + 7);
/// Organic users pay on the day they subscribe, so the next payment is a month later.
DateTime get subscribeRenews => DateTime(trialStart.year, trialStart.month + 1, trialStart.day);
DateTime get secondCharge => DateTime(chargeOn.year, chargeOn.month + 1, chargeOn.day);

String dm(DateTime d, String lang) => DateFormat(lang == 'hi' ? 'd MMMM' : 'd MMM', lang).format(d);
String dmy(DateTime d, String lang) => DateFormat(lang == 'hi' ? 'd MMMM y' : 'd MMM y', lang).format(d);

class W {
  const W(this.lang);
  final String lang;
  String _(String en, String hi) => lang == 'hi' ? hi : en;

  // paywall: one message in the title, one quiet line under it
  String get headFirst => _('Ask Dhruv every day', 'हर दिन ध्रुव से पूछें');
  String get subFirst => _('Your chart, best time and good dates.', 'आपकी कुंडली, सही समय और अच्छी तारीखें।');
  String get headBestTime => _('See your best time today', 'आज का सही समय देखें');
  String get subBestTime => _('Get a reminder before it starts.', 'शुरू होने से पहले रिमाइंडर पाएँ।');
  String get headDates => _('See your good days ahead', 'आगे के अच्छे दिन देखें');
  String get subDates => _('From the calendar for your city.', 'आपके शहर के पंचांग से।');
  String get example => _('Example', 'उदाहरण');
  String get mute => _('Turn sound off', 'आवाज़ बंद करें');
  String get unmute => _('Turn sound on', 'आवाज़ चालू करें');
  String get startTrial => _('Start 7 free days', '7 दिन मुफ़्त शुरू करें');
  String get subscribe => _('Subscribe', 'सब्सक्राइब करें');
  String get lineTrial => _('7 days free, then ₹299 a month.', '7 दिन मुफ़्त, फिर ₹299 महीना।');
  String get lineSubscribe => _('₹299 a month.', '₹299 महीना।');
  String get lineCancel => _('Cancel anytime in Google Play.', 'Google Play में कभी भी रद्द करें।');
  String get skip => _('Skip', 'छोड़ें');
  String get monthly => _('Monthly', 'मासिक');

  // first answer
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
  String cancelled(DateTime until) => _('Cancelled. Premium stays until ${dmy(until, lang)}. You will not be charged.',
      'रद्द हो गया। ${dmy(until, lang)} तक प्रीमियम चलेगा। कोई पैसा नहीं कटेगा।');
  String nextMonthly(DateTime on) => _('₹299 will be charged on ${dmy(on, lang)} unless you cancel.', '${dmy(on, lang)} को ₹299 कटेंगे, अगर आप रद्द न करें।');
  String get playSheet => _('Google Play · preview only', 'Google Play · सिर्फ़ प्रीव्यू');
  String get cancelSub => _('Cancel subscription', 'सब्सक्रिप्शन रद्द करें');
  String get resub => _('Restore subscription', 'सब्सक्रिप्शन दोबारा चालू करें');
  String get close => _('Close', 'बंद करें');

}
