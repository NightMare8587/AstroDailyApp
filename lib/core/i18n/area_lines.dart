/// The one line under the five areas on Today. Fixed wording, chosen by the area's score; on an ordinary day (3) the
/// line also turns with the date, so a week never repeats one.
typedef _Line = (String en, String hi);

const Map<String, _Line> _goEasy = {
  'career': ('Keep today’s work simple. Check it twice.', 'आज काम सीधा रखें और दो बार जाँच लें।'),
  'money': ('Sleep on any big purchase.', 'बड़ी खरीदारी पर एक रात सोच लें।'),
  'relationships': ('Give a touchy topic some time.', 'नाज़ुक बात को थोड़ा समय दें।'),
  'health': ('Keep the evening light and sleep early.', 'शाम हल्की रखें और जल्दी सोएँ।'),
  'mind': ('Take ten quiet minutes without your phone.', 'दस मिनट फ़ोन के बिना शांत बैठें।'),
};

const Map<String, _Line> _good = {
  'career': ('A good day to share your idea at work.', 'आज काम पर अपनी बात रखने का अच्छा दिन है।'),
  'money': ('A good day to sort out your budget.', 'आज अपना बजट ठीक करने का अच्छा दिन है।'),
  'relationships': ('A good day to say what you feel.', 'आज दिल की बात कहने का अच्छा दिन है।'),
  'health': ('A good day to restart a healthy habit.', 'आज कोई अच्छी आदत फिर शुरू करें।'),
  'mind': ('A good day to learn something new.', 'आज कुछ नया सीखने का अच्छा दिन है।'),
};

const Map<String, List<_Line>> _ordinary = {
  'career': [
    ('Finish one pending task before you start another.', 'एक अधूरा काम पूरा करें, फिर नया शुरू करें।'),
    ('Plan your most important task first.', 'सबसे ज़रूरी काम की योजना पहले बनाएँ।'),
    ('Reply to one message you have put off.', 'जिस संदेश का जवाब टाल रहे थे, वह भेज दें।'),
    ('Ask if something is not clear.', 'कोई बात साफ़ न हो तो पूछ लें।'),
    ('Tidy your work space for five minutes.', 'पाँच मिनट अपनी काम की जगह ठीक करें।'),
    ('Write down what you finished today.', 'आज जो काम पूरा हुआ, उसे लिख लें।'),
    ('Help a colleague with one small thing.', 'किसी साथी की एक छोटे काम में मदद करें।'),
  ],
  'money': [
    ('Check one bill or plan you have forgotten.', 'कोई भूला हुआ बिल या प्लान देख लें।'),
    ('Note what you spend today.', 'आज का खर्च लिख लें।'),
    ('Look at your last few payments.', 'अपने पिछले कुछ भुगतान देख लें।'),
    ('Make a list before you shop.', 'खरीदारी से पहले सूची बना लें।'),
    ('Put a small amount aside.', 'थोड़े पैसे अलग रख दें।'),
    ('Check which due date comes next.', 'देख लें कि अगली भुगतान तारीख कौन सी है।'),
    ('Cancel one thing you no longer use.', 'जो चीज़ अब काम नहीं आती, उसका भुगतान बंद करें।'),
  ],
  'relationships': [
    ('Ask about their day, and just listen.', 'उनसे दिन का हाल पूछें और बस सुनें।'),
    ('Thank someone for a small thing.', 'किसी को छोटी सी बात के लिए धन्यवाद कहें।'),
    ('Call someone you have not spoken to lately.', 'जिनसे कुछ समय से बात नहीं हुई, उन्हें फ़ोन करें।'),
    ('Share one meal without your phone.', 'एक बार का खाना फ़ोन के बिना साथ खाएँ।'),
    ('Send a kind message to someone close.', 'किसी अपने को प्यार भरा संदेश भेजें।'),
    ('Keep a small promise you made.', 'किया हुआ कोई छोटा वादा निभाएँ।'),
    ('Give someone your full attention for a while.', 'कुछ देर किसी को अपना पूरा ध्यान दें।'),
  ],
  'health': [
    ('Take a short walk after a meal.', 'खाने के बाद थोड़ा टहल लें।'),
    ('Drink a glass of water now.', 'अभी एक गिलास पानी पी लें।'),
    ('Stretch for five minutes.', 'पाँच मिनट शरीर को स्ट्रेच करें।'),
    ('Eat one meal slowly today.', 'आज एक बार का खाना धीरे-धीरे खाएँ।'),
    ('Rest your eyes from screens for a while.', 'आँखों को कुछ देर स्क्रीन से आराम दें।'),
    ('Take the stairs once if you can.', 'हो सके तो एक बार सीढ़ियों से जाएँ।'),
    ('Go to bed at your usual time.', 'अपने रोज़ के समय पर सोएँ।'),
  ],
  'mind': [
    ('Do one thing at a time today.', 'आज एक समय में एक ही काम करें।'),
    ('Write down what is on your mind.', 'मन में जो चल रहा है, उसे लिख लें।'),
    ('Take five slow breaths before you reply.', 'जवाब देने से पहले पाँच गहरी साँसें लें।'),
    ('Read a few pages of something you like.', 'अपनी पसंद की किसी किताब के कुछ पन्ने पढ़ें।'),
    ('Step outside for a few minutes.', 'कुछ मिनट बाहर खुली हवा में जाएँ।'),
    ('Leave one small worry for tomorrow.', 'एक छोटी चिंता कल पर छोड़ दें।'),
    ('Notice one good thing around you.', 'अपने आसपास की एक अच्छी बात पर ध्यान दें।'),
  ],
};

/// Null for an area this app does not know.
String? areaLine({required String area, required int score, required String date, required String lang}) {
  final _Line? line;
  if (score >= 4) {
    line = _good[area];
  } else if (score <= 2) {
    line = _goEasy[area];
  } else {
    final lines = _ordinary[area];
    final d = DateTime.tryParse(date);
    final day = d == null ? 0 : DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
    line = lines == null ? null : lines[(day + _ordinary.keys.toList().indexOf(area)) % lines.length];
  }
  return line == null ? null : (lang == 'hi' ? line.$2 : line.$1);
}
