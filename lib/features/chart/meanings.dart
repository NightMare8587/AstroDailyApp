import '../../core/api/models.dart';

// DRAFT TEXT. Written by the model in plain, general terms and not yet checked by a Jyotish reviewer. Every line here
// must be reviewed (English and Hindi) before launch.

/// What each of the three core points stands for.
const bodyMeaning = <String, Named>{
  'Sun': Named(
    'In Vedic astrology the Sun is the soul (atma). It shows your core self: confidence, vitality, purpose, and how you deal with authority and with father figures.',
    'वैदिक ज्योतिष में सूर्य आत्मा है। यह आपका मूल स्वभाव दिखाता है: आत्मविश्वास, ऊर्जा, उद्देश्य, और अधिकारियों व पिता समान लोगों के साथ आपका व्यवहार।',
  ),
  'Moon': Named(
    'The Moon is the mind. It shows how you feel and react, what makes you feel safe, and your bond with your mother. Its sign is your Moon sign (rashi), the one used for daily predictions and for the dasha periods.',
    'चंद्रमा मन है। यह दिखाता है कि आप कैसा महसूस करते हैं और कैसे प्रतिक्रिया देते हैं, किस बात से सुरक्षित लगता है, और माँ से आपका जुड़ाव। इसकी राशि आपकी चंद्र राशि है, जिससे दैनिक फल और दशा देखी जाती है।',
  ),
  'Lagna': Named(
    'The Lagna (ascendant) is the sign that was rising on the eastern horizon at the moment you were born. It shows your body, your first impression and your approach to life, and it is the starting point of the twelve houses.',
    'लग्न वह राशि है जो आपके जन्म के क्षण पूर्वी क्षितिज पर उदय हो रही थी। यह आपका शरीर, पहला प्रभाव और जीवन के प्रति दृष्टिकोण दिखाता है, और बारह भावों की शुरुआत यहीं से होती है।',
  ),
};

/// How each point tends to show in each sign, indexed by sign number - 1.
const signMeaning = <String, List<Named>>{
  'Sun': [
    Named('Bold, direct and quick to start. You lead by acting first. Impatience is the thing to watch.', 'साहसी, सीधे और शुरुआत करने में तेज। आप पहले कदम उठाकर नेतृत्व करते हैं। जल्दबाज़ी पर ध्यान रखें।'),
    Named('Steady, practical and loyal. You build slowly and value comfort and security.', 'स्थिर, व्यावहारिक और वफ़ादार। आप धीरे-धीरे निर्माण करते हैं और सुख व सुरक्षा को महत्व देते हैं।'),
    Named('Curious, quick and talkative. You learn by exchanging ideas and like variety.', 'जिज्ञासु, तेज़ और बातूनी। आप विचारों के आदान-प्रदान से सीखते हैं और विविधता पसंद करते हैं।'),
    Named('Caring and protective. Your sense of self is tied to family, home and feelings.', 'देखभाल करने वाले और रक्षक। आपकी पहचान परिवार, घर और भावनाओं से जुड़ी होती है।'),
    Named('Warm, proud and generous. You want to be seen and you lead with heart.', 'गर्मजोशी वाले, स्वाभिमानी और उदार। आप चाहते हैं कि आपको देखा जाए और आप दिल से नेतृत्व करते हैं।'),
    Named('Careful, analytical and helpful. You improve things through detail and service.', 'सावधान, विश्लेषण करने वाले और मददगार। आप बारीकी और सेवा से चीज़ें बेहतर बनाते हैं।'),
    Named('Fair-minded and sociable. You look for balance and do well in partnerships.', 'न्यायप्रिय और मिलनसार। आप संतुलन चाहते हैं और साझेदारी में अच्छा करते हैं।'),
    Named('Intense, private and determined. You look beneath the surface of things.', 'तीव्र, अंतर्मुखी और दृढ़। आप चीज़ों की गहराई तक देखते हैं।'),
    Named('Hopeful, honest and drawn to learning, travel and meaning.', 'आशावादी, ईमानदार और सीखने, यात्रा व अर्थ की खोज की ओर आकर्षित।'),
    Named('Disciplined and ambitious. You work patiently towards long goals.', 'अनुशासित और महत्वाकांक्षी। आप लंबे लक्ष्यों की ओर धैर्य से काम करते हैं।'),
    Named('Independent and idealistic. You think about groups, ideas and the future.', 'स्वतंत्र और आदर्शवादी। आप समूह, विचार और भविष्य के बारे में सोचते हैं।'),
    Named('Gentle, imaginative and intuitive. You are drawn to compassion and the inner life.', 'कोमल, कल्पनाशील और सहज-बोध वाले। आप करुणा और भीतरी जीवन की ओर खिंचते हैं।'),
  ],
  'Moon': [
    Named('You feel quickly and want to act on it. Doing something is how you settle.', 'आप जल्दी महसूस करते हैं और उस पर कुछ करना चाहते हैं। कुछ करने से ही आप शांत होते हैं।'),
    Named('Calm and comfort-loving. You need routine and are slow to change your mind.', 'शांत और आराम पसंद। आपको दिनचर्या चाहिए और आप राय बदलने में धीमे हैं।'),
    Named('A restless, lively mind. Talking, reading and moving around settle you.', 'चंचल और सक्रिय मन। बात करना, पढ़ना और घूमना आपको शांत करता है।'),
    Named('Deeply sensitive and nurturing. You need home and a sense of belonging.', 'गहरे संवेदनशील और पालन करने वाले। आपको घर और अपनेपन का एहसास चाहिए।'),
    Named('Big-hearted and expressive. You need appreciation and warmth around you.', 'बड़े दिल वाले और अभिव्यक्त। आपको सराहना और अपनापन चाहिए।'),
    Named('You think things through and can worry. Order and useful work calm you.', 'आप हर बात पर सोचते हैं और चिंता कर सकते हैं। व्यवस्था और उपयोगी काम आपको शांत करते हैं।'),
    Named('You need harmony and dislike conflict. Company and fairness steady you.', 'आपको सामंजस्य चाहिए और टकराव पसंद नहीं। साथ और निष्पक्षता आपको स्थिर रखते हैं।'),
    Named('Deep, guarded feelings with a strong memory and strong loyalty.', 'गहरी और छिपी हुई भावनाएँ, मज़बूत याददाश्त और गहरी निष्ठा।'),
    Named('Hopeful and free-spirited. You need space and a purpose to look towards.', 'आशावादी और स्वतंत्र मन। आपको खुली जगह और आगे देखने के लिए उद्देश्य चाहिए।'),
    Named('Reserved and controlled with feelings. You stay steady under pressure.', 'भावनाओं में संयमित और कम बोलने वाले। दबाव में भी स्थिर रहते हैं।'),
    Named('Thoughtful and a little detached. You need friends and your own freedom.', 'विचारशील और थोड़े निर्लिप्त। आपको मित्र और अपनी आज़ादी चाहिए।'),
    Named('Empathic and dreamy. You need quiet and time alone to recover.', 'सहानुभूतिपूर्ण और स्वप्निल। उबरने के लिए आपको शांति और अकेला समय चाहिए।'),
  ],
  'Lagna': [
    Named('You come across as energetic and direct, quick to begin and slow to wait.', 'आप ऊर्जावान और सीधे दिखते हैं, शुरू करने में तेज़ और इंतज़ार में धीमे।'),
    Named('You come across as calm, steady and pleasant, with a liking for comfort.', 'आप शांत, स्थिर और सुखद लगते हैं, और आराम पसंद करते हैं।'),
    Named('You come across as lively, curious and talkative, often looking young.', 'आप चंचल, जिज्ञासु और बातूनी लगते हैं, और अक्सर युवा दिखते हैं।'),
    Named('You come across as gentle and sensitive; your mood tends to show on your face.', 'आप कोमल और संवेदनशील लगते हैं; आपका मूड अक्सर चेहरे पर दिखता है।'),
    Named('You come across as confident and dignified, a natural presence in a room.', 'आप आत्मविश्वासी और गरिमामय लगते हैं, किसी भी सभा में आपकी उपस्थिति दिखती है।'),
    Named('You come across as modest, neat and observant, careful in how you act.', 'आप विनम्र, सुव्यवस्थित और पैनी नज़र वाले लगते हैं, और सोच-समझकर चलते हैं।'),
    Named('You come across as charming, courteous and tactful, with an eye for beauty.', 'आप आकर्षक, शिष्ट और व्यवहारकुशल लगते हैं, और सुंदरता की परख रखते हैं।'),
    Named('You come across as intense, magnetic and reserved, with strong willpower.', 'आप तीव्र, चुंबकीय और संयमित लगते हैं, और इच्छाशक्ति मज़बूत है।'),
    Named('You come across as open, cheerful and honest, with a love of freedom.', 'आप खुले, प्रसन्न और ईमानदार लगते हैं, और आज़ादी पसंद करते हैं।'),
    Named('You come across as serious, mature and responsible, a patient builder.', 'आप गंभीर, परिपक्व और ज़िम्मेदार लगते हैं, एक धैर्यवान निर्माता।'),
    Named('You come across as friendly, thoughtful and a little unconventional.', 'आप मिलनसार, विचारशील और थोड़े अलग तरह के लगते हैं।'),
    Named('You come across as soft, kind and dreamy, adaptable and private.', 'आप कोमल, दयालु और स्वप्निल लगते हैं, लचीले और निजी स्वभाव के।'),
  ],
};
