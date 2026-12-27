import '../../core/api/models.dart';

class MatchCheckCopy {
  const MatchCheckCopy({
    required this.short,
    required this.looksAt,
    required this.full,
    required this.partial,
    required this.zero,
    required this.tryTogether,
  });

  final Named short;
  final Named looksAt;
  final Named full;
  final Named partial;
  final Named zero;
  final Named tryTogether;
}

const matchCheckCopy = {
  'nadi': MatchCheckCopy(
    short: Named('Health, energy', 'स्वास्थ्य, ऊर्जा'),
    looksAt: Named(
      'This check compares the traditional Nadi groups of your birth stars. Nadi groups are symbolic ways of describing energy.',
      'इस कूट में आपके जन्म नक्षत्रों के पारंपरिक नाड़ी समूहों की तुलना होती है। ये समूह ऊर्जा को प्रतीकात्मक रूप से बताते हैं।',
    ),
    full: Named(
      'Your birth stars fall into different Nadi groups. The traditional scoring gives this pairing full points.',
      'आपके जन्म नक्षत्र अलग नाड़ी समूहों में हैं। पारंपरिक गणना में इस जोड़ी को पूरे गुण मिलते हैं।',
    ),
    partial: Named(
      'This result shows some agreement in the Nadi scoring.',
      'नाड़ी की गणना में यहाँ कुछ मेल दिखता है।',
    ),
    zero: Named(
      'Your birth stars fall into the same Nadi group. The tradition recognises exceptions. Ask an astrologer to review the full charts before drawing conclusions.',
      'आपके जन्म नक्षत्र एक ही नाड़ी समूह में हैं। परंपरा में इसके अपवाद माने जाते हैं। किसी निष्कर्ष से पहले किसी ज्योतिषी से पूरी कुंडलियाँ देखने के लिए कहें।',
    ),
    tryTogether: Named(
      'Ask each other how you like to rest and recharge after a busy day.',
      'एक-दूसरे से पूछें कि व्यस्त दिन के बाद किस तरह का आराम अच्छा लगता है।',
    ),
  ),
  'bhakoot': MatchCheckCopy(
    short: Named('Emotional bond', 'भावनात्मक बंधन'),
    looksAt: Named(
      'Bhakoot compares the positions of your Moon signs. Traditionally, it is read as a clue about emotional rhythms and shared life.',
      'भकूट में दोनों की चंद्र राशियों की स्थिति देखी जाती है। परंपरा में इसे भावनात्मक तालमेल और साझा जीवन का एक संकेत माना जाता है।',
    ),
    full: Named(
      'Tradition reads this Moon-sign pairing as supportive of shared routines and plans.',
      'परंपरा में इस राशि-जोड़ी को साझा दिनचर्या और योजनाओं के लिए अनुकूल माना जाता है।',
    ),
    partial: Named(
      'This pairing suggests some common ground and some differences in what feels familiar.',
      'यह जोड़ी कुछ समानताओं और सहजता की अपनी-अपनी आदतों की ओर इशारा करती है।',
    ),
    zero: Named(
      'This Moon-sign pairing gets zero in the standard scoring. The tradition recognises exceptions. Ask an astrologer to review the full charts before drawing conclusions.',
      'सामान्य गणना में इस राशि-जोड़ी को शून्य गुण मिलते हैं। परंपरा में इसके अपवाद माने जाते हैं। किसी निष्कर्ष से पहले किसी ज्योतिषी से पूरी कुंडलियाँ देखने के लिए कहें।',
    ),
    tryTogether: Named(
      'Each name one routine that makes you feel at home and find a way to include both.',
      'आप दोनों एक ऐसी आदत बताएँ जो अपनापन महसूस कराती है, और दोनों के लिए जगह बनाएँ।',
    ),
  ),
  'gana': MatchCheckCopy(
    short: Named('Temperament', 'स्वभाव'),
    looksAt: Named(
      'Each birth star belongs to a traditional temperament group. Gana compares the two groups.',
      'हर जन्म नक्षत्र स्वभाव के एक पारंपरिक समूह में आता है। गण में इन दोनों समूहों की तुलना होती है।',
    ),
    full: Named(
      'The two groups are traditionally seen as easy to get along with.',
      'परंपरा में इन दो समूहों के बीच सहज तालमेल माना जाता है।',
    ),
    partial: Named(
      'Some reactions may feel familiar, while others take time to understand.',
      'कुछ प्रतिक्रियाएँ जानी-पहचानी लग सकती हैं। कुछ को समझने में समय लग सकता है।',
    ),
    zero: Named(
      'The groups are read as having different ways of reacting. Take time to hear how each of you sees a situation.',
      'इन समूहों की प्रतिक्रिया देने के तरीके अलग माने जाते हैं। किसी स्थिति में दोनों का नज़रिया सुनने के लिए समय निकालें।',
    ),
    tryTogether: Named(
      'When plans change suddenly, ask whether the other person wants time or help making a new plan.',
      'योजना अचानक बदले तो पूछें कि दूसरे को थोड़ा समय चाहिए या नई योजना बनाने में मदद।',
    ),
  ),
  'graha_maitri': MatchCheckCopy(
    short: Named('Friendship', 'मन की मित्रता'),
    looksAt: Named(
      'This check looks at how friendly the planets associated with your Moon signs are considered in tradition.',
      'ग्रह मैत्री में देखा जाता है कि आपकी चंद्र राशियों के स्वामी ग्रह परंपरा में कितने मित्र माने जाते हैं।',
    ),
    full: Named(
      'This pairing is traditionally read as supportive of understanding each other’s ideas.',
      'परंपरा में इस जोड़ी को एक-दूसरे की बात समझने के लिए अनुकूल माना जाता है।',
    ),
    partial: Named(
      'Some ideas may click easily. Others are worth explaining in your own words.',
      'कुछ बातों पर समझ जल्दी बन सकती है। बाकी को अपने शब्दों में समझाना मददगार होगा।',
    ),
    zero: Named(
      'The traditional pairing suggests different ways of thinking. Give each other room to explain.',
      'पारंपरिक गणना सोचने के अलग तरीकों का संकेत देती है। एक-दूसरे को अपनी बात समझाने की जगह दें।',
    ),
    tryTogether: Named(
      'Before replying to a disagreement, say what you heard and check you understood.',
      'असहमति में जवाब देने से पहले बताएं कि आपने क्या सुना और पूछें कि आपने ठीक समझा या नहीं।',
    ),
  ),
  'yoni': MatchCheckCopy(
    short: Named('Closeness', 'आत्मीयता'),
    looksAt: Named(
      'Each birth star is linked to an animal. The pairing is traditionally read as a clue to how naturally you feel comfortable and close.',
      'हर जन्म नक्षत्र एक पशु से जुड़ा होता है। परंपरा में इस जोड़ी को आपके बीच सहजता और निकटता का एक संकेत माना जाता है।',
    ),
    full: Named(
      'The pairing is traditionally read as an easy fit in how you express closeness.',
      'परंपरा में इस जोड़ी के करीब आने के तरीकों में सहज मेल माना जाता है।',
    ),
    partial: Named(
      'There may be some common ground. Talking about affection and comfort can help where your styles differ.',
      'कुछ बातों में सहज मेल हो सकता है। जहाँ तरीके अलग हों, वहाँ स्नेह और सहजता पर बात करना मददगार हो सकता है।',
    ),
    zero: Named(
      'The traditional pairing suggests different styles of closeness. Give each other time and ask what feels comfortable.',
      'पारंपरिक गणना निकटता के अलग तरीकों की ओर इशारा करती है। एक-दूसरे को समय दें और पूछें कि क्या सहज लगता है।',
    ),
    tryTogether: Named(
      'Tell each other what makes you feel cared for, and ask before assuming.',
      'एक-दूसरे को बताएं कि किस बात से प्यार और देखभाल महसूस होती है। अंदाज़ा लगाने से पहले पूछें।',
    ),
  ),
  'tara': MatchCheckCopy(
    short: Named('Birth stars', 'जन्म नक्षत्र'),
    looksAt: Named(
      'Tara counts the distance from one birth star to the other, looking in both directions.',
      'तारा कूट में दोनों जन्म नक्षत्रों के बीच की दूरी दोनों दिशाओं में गिनी जाती है।',
    ),
    full: Named(
      'The traditional count is favourable in both directions.',
      'पारंपरिक गिनती में दोनों दिशाओं का मेल अनुकूल है।',
    ),
    partial: Named(
      'The traditional count is favourable in one direction.',
      'पारंपरिक गिनती में एक दिशा का मेल अनुकूल है।',
    ),
    zero: Named(
      'The traditional count has a low fit in both directions. You can still talk about what support feels like in practice.',
      'पारंपरिक गिनती में दोनों दिशाओं का मेल कम है। आप फिर भी बात कर सकते हैं कि असल जीवन में किस तरह का साथ अच्छा लगता है।',
    ),
    tryTogether: Named(
      'Each name one small thing the other person could do to support you this week.',
      'आप दोनों एक छोटी-सी बात बताएं जिससे इस हफ़्ते एक-दूसरे का साथ दे सकें।',
    ),
  ),
  'vashya': MatchCheckCopy(
    short: Named('Influence', 'आपसी प्रभाव'),
    looksAt: Named(
      'Vashya compares the traditional groups associated with your Moon signs, as a way to talk about mutual influence.',
      'वश्य में चंद्र राशियों के पारंपरिक समूहों की तुलना होती है। इसे आपसी प्रभाव पर बात करने का एक तरीका माना जाता है।',
    ),
    full: Named(
      'This pairing is traditionally read as a sign that taking turns can feel easy.',
      'परंपरा में इस जोड़ी के लिए बारी-बारी से पहल करना सहज माना जाता है।',
    ),
    partial: Named(
      'Taking turns may come easily in some situations and take more care in others.',
      'कुछ स्थितियों में बारी-बारी से पहल करना सहज हो सकता है। कुछ में थोड़ा ध्यान देना पड़ सकता है।',
    ),
    zero: Named(
      'Your groups suggest different ways of taking the lead. Make space for both voices when deciding together.',
      'आपके समूह पहल करने के अलग तरीकों की ओर इशारा करते हैं। मिलकर फ़ैसला करते समय दोनों की बात सुनें।',
    ),
    tryTogether: Named(
      'Take turns choosing a shared activity. Ask what made the choice feel fair.',
      'किसी साझा गतिविधि को बारी-बारी से चुनें। पूछें कि यह तरीका दोनों को कितना ठीक लगा।',
    ),
  ),
  'varna': MatchCheckCopy(
    short: Named('Outlook', 'नज़रिया'),
    looksAt: Named(
      'Varna compares traditional Moon-sign groups, here used as a way to reflect on outlook and priorities.',
      'वर्ण में चंद्र राशियों के पारंपरिक समूहों की तुलना होती है। यहाँ इसे नज़रिए और प्राथमिकताओं पर सोचने का एक तरीका मानें।',
    ),
    full: Named(
      'This pairing gets full points in the traditional comparison of outlooks.',
      'नज़रिए की पारंपरिक तुलना में इस जोड़ी को पूरे गुण मिलते हैं।',
    ),
    partial: Named(
      'The scoring suggests some common ground in outlook.',
      'गणना नज़रिए में कुछ समानता की ओर इशारा करती है।',
    ),
    zero: Named(
      'This pairing gets zero in the traditional scoring. Talk about your own priorities and listen with curiosity.',
      'पारंपरिक गणना में इस जोड़ी को शून्य गुण मिलते हैं। अपनी प्राथमिकताओं पर बात करें और उत्सुकता से एक-दूसरे की सुनें।',
    ),
    tryTogether: Named(
      'Each name something that matters to you and tell the other person why.',
      'आप दोनों एक ऐसी बात बताएं जो आपके लिए मायने रखती है और उसकी वजह साझा करें।',
    ),
  ),
};
