/// A short, documented fact shown under the day's worship. Each says where it comes from: tradition, scripture, history
/// or astronomy. These are drafts for a scholar to check before release; a Hindi reader should check every Hindi line.
class WorshipFact {
  const WorshipFact(this.kind, this.en, this.hi);
  final FactKind kind;
  final String en, hi;
  String text(String lang) => lang == 'hi' ? hi : en;
}

enum FactKind {
  tradition('Tradition', 'परंपरा'),
  scripture('Scripture', 'शास्त्र'),
  history('History', 'इतिहास'),
  astronomy('Astronomy', 'खगोल');

  const FactKind(this.en, this.hi);
  final String en, hi;
  String label(String lang) => lang == 'hi' ? hi : en;
}

/// By weekday: Monday = 1 .. Sunday = 7.
const worshipFacts = <int, List<WorshipFact>>{
  1: [
    WorshipFact(FactKind.tradition, 'Om Namah Shivaya is called the five-syllable mantra: na, mah, shi, va, ya.',
        'ॐ नमः शिवाय को पंचाक्षर मंत्र कहते हैं, क्योंकि इसमें पाँच अक्षर हैं: न, मः, शि, वा, य।'),
    WorshipFact(FactKind.tradition, 'Monday is traditionally Shiva\'s day. Many devotees fast and offer water or bel leaves.',
        'सोमवार परंपरा से शिव जी का दिन माना जाता है। बहुत भक्त व्रत रखते हैं और जल या बेलपत्र चढ़ाते हैं।'),
    WorshipFact(FactKind.tradition, 'The twelve Jyotirlingas, such as Kedarnath, Somnath and Kashi Vishwanath, are the best-known Shiva shrines.',
        'बारह ज्योतिर्लिंग, जैसे केदारनाथ, सोमनाथ और काशी विश्वनाथ, शिव जी के सबसे प्रसिद्ध तीर्थ माने जाते हैं।'),
  ],
  2: [
    WorshipFact(FactKind.history, 'The Hanuman Chalisa was written by the poet-saint Tulsidas in the 16th century, in Awadhi.',
        'हनुमान चालीसा 16वीं सदी में कवि-संत तुलसीदास ने अवधी भाषा में लिखी थी।'),
    WorshipFact(FactKind.tradition, '"Chalisa" means forty: the hymn has 40 verses.',
        'चालीसा का अर्थ है चालीस: इस स्तुति में 40 चौपाइयाँ हैं।'),
    WorshipFact(FactKind.tradition, 'Many devotees visit Hanuman temples on Tuesdays and Saturdays.',
        'मंगलवार और शनिवार को बहुत भक्त हनुमान जी के मंदिर जाते हैं।'),
  ],
  3: [
    WorshipFact(FactKind.tradition, 'Ganesha is remembered first in many rituals, as the remover of obstacles.',
        'गणेश जी को कई पूजाओं में सबसे पहले याद किया जाता है, क्योंकि उन्हें विघ्नहर्ता माना जाता है।'),
    WorshipFact(FactKind.history, 'Lokmanya Tilak turned Ganesh Chaturthi into a large public festival in Pune in 1893.',
        'गणेश चतुर्थी को पुणे में लोकमान्य तिलक ने 1893 में बड़े सार्वजनिक उत्सव का रूप दिया।'),
    WorshipFact(FactKind.tradition, 'Durva grass is a traditional offering to Ganesha.',
        'दूर्वा घास गणेश जी को चढ़ाने की पारंपरिक वस्तु है।'),
  ],
  4: [
    WorshipFact(FactKind.tradition, 'Thursday is traditionally linked to Vishnu and to Brihaspati, the teacher of the gods. Many wear or offer yellow.',
        'गुरुवार परंपरा से भगवान विष्णु और देवताओं के गुरु बृहस्पति से जुड़ा है। बहुत लोग पीला रंग पहनते या चढ़ाते हैं।'),
    WorshipFact(FactKind.scripture, 'The Vishnu Sahasranama, the thousand names of Vishnu, is in the Mahabharata, recited by Bhishma to Yudhishthira.',
        'विष्णु सहस्रनाम, यानी विष्णु जी के हज़ार नाम, महाभारत में हैं, जहाँ भीष्म ने इन्हें युधिष्ठिर को सुनाया था।'),
    WorshipFact(FactKind.tradition, '"Om Namo Bhagavate Vasudevaya" is called the twelve-syllable mantra, counting Om.',
        'ॐ नमो भगवते वासुदेवाय को द्वादशाक्षर मंत्र कहते हैं, क्योंकि ॐ सहित इसमें बारह अक्षर हैं।'),
  ],
  5: [
    WorshipFact(FactKind.tradition, 'According to the Puranas, Lakshmi rose from the ocean when the gods and demons churned it.',
        'पुराणों के अनुसार, देवताओं और असुरों के समुद्र मंथन से लक्ष्मी जी प्रकट हुईं।'),
    WorshipFact(FactKind.scripture, 'The Shri Sukta, a hymn to Lakshmi, is a Vedic hymn found in the supplement (khila) of the Rigveda.',
        'श्री सूक्त लक्ष्मी जी की वैदिक स्तुति है, जो ऋग्वेद के परिशिष्ट (खिल) में मिलती है।'),
    WorshipFact(FactKind.tradition, 'Friday is Lakshmi\'s day, and the main Diwali puja is offered to her.',
        'शुक्रवार लक्ष्मी जी का दिन माना जाता है, और दिवाली की मुख्य पूजा लक्ष्मी जी की होती है।'),
  ],
  6: [
    WorshipFact(FactKind.astronomy, 'Saturn takes about 29.5 years to go around the Sun, so it stays about 2.5 years in each zodiac sign.',
        'शनि को सूर्य का एक चक्कर लगाने में लगभग 29.5 साल लगते हैं, यानी हर राशि में करीब ढाई साल।'),
    WorshipFact(FactKind.tradition, 'Sade Sati is the roughly 7.5-year time when Saturn passes through the three signs around your Moon sign.',
        'साढ़े साती वह लगभग साढ़े सात साल का समय है जब शनि आपकी चंद्र राशि के आसपास की तीन राशियों से गुज़रता है।'),
    WorshipFact(FactKind.tradition, 'Many devotees also worship Hanuman on Saturday, and offer a sesame oil lamp to Shani.',
        'बहुत भक्त शनिवार को हनुमान जी की भी पूजा करते हैं, और शनि देव को तिल के तेल का दीपक चढ़ाते हैं।'),
  ],
  7: [
    WorshipFact(FactKind.scripture, 'The Aditya Hridayam is in the Ramayana (Yuddha Kanda): the sage Agastya taught it to Rama before the battle with Ravana.',
        'आदित्य हृदयम रामायण (युद्ध कांड) में है। रावण से युद्ध से पहले ऋषि अगस्त्य ने इसे श्री राम को सिखाया था।'),
    WorshipFact(FactKind.history, 'The Konark Sun Temple in Odisha (13th century) is built as a chariot with 24 wheels and 7 horses.',
        'ओडिशा का कोणार्क सूर्य मंदिर (13वीं सदी) रथ के आकार का है, जिसमें 24 पहिये और 7 घोड़े हैं।'),
    WorshipFact(FactKind.tradition, 'Surya Namaskar and offering water to the rising Sun are traditional morning practices.',
        'सूर्य नमस्कार और उगते सूर्य को जल (अर्घ्य) देना सुबह की पारंपरिक साधनाएँ हैं।'),
  ],
};
