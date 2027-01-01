import '../core/api/decision.dart';
import '../core/api/models.dart';
import '../core/api/muhurta.dart';
import 'words.dart';

/// PREVIEW ONLY. A prepared first answer for each choice, with one good date.
DecisionAnswer previewAnswer(String choice) {
  final (question, first, second) = switch (choice) {
    'love' => (
        const Named('What is coming in my love life?', 'मेरे प्रेम जीवन में आगे क्या है?'),
        const Named('Meera, this leans warm. Venus, the planet of love, favours open talk over waiting.', 'मीरा, झुकाव अच्छा है। प्रेम का ग्रह शुक्र इंतज़ार से ज़्यादा खुली बातचीत के पक्ष में है।'),
        const Named('Pick a calm day for the talk you have been putting off.', 'जो बात टल रही है, उसके लिए कोई शांत दिन चुनें।'),
      ),
    'money' => (
        const Named('Will my money situation improve?', 'क्या मेरी पैसों की स्थिति सुधरेगी?'),
        const Named('Meera, this leans towards slow, steady gains. Saturn, the planet of patience, favours saving over quick wins.', 'मीरा, झुकाव धीरे और टिककर बढ़ने की ओर है। धैर्य का ग्रह शनि जल्दी कमाई से ज़्यादा बचत के पक्ष में है।'),
        const Named('Write down this month’s spending before any big decision.', 'बड़े फ़ैसले से पहले इस महीने का खर्च लिखें।'),
      ),
    'family' => (
        const Named('How can things get better at home?', 'घर का माहौल कैसे सुधरे?'),
        const Named('Meera, your chart favours patience at home. One honest talk will ease a lot.', 'मीरा, घर में धैर्य आपके पक्ष में है। एक सच्ची बातचीत बहुत कुछ आसान करेगी।'),
        const Named('Listen first, then say what you need.', 'पहले सुनें, फिर अपनी बात कहें।'),
      ),
    'studies' => (
        const Named('Will I do well in my studies?', 'क्या मेरी पढ़ाई अच्छी रहेगी?'),
        const Named('Meera, your chart supports study this season. Short, regular hours will work best.', 'मीरा, यह समय पढ़ाई के पक्ष में है। रोज़ थोड़े घंटे सबसे अच्छे रहेंगे।'),
        const Named('Start with the subject you keep leaving for later.', 'जो विषय टालते हैं, उसी से शुरू करें।'),
      ),
    'other' => (
        const Named('What should I focus on now?', 'अभी मुझे किस पर ध्यान देना चाहिए?'),
        const Named('Meera, finishing what you have started matters most now.', 'मीरा, अभी शुरू किए काम पूरे करना सबसे ज़रूरी है।'),
        const Named('Choose one thing this week and see it through.', 'इस हफ़्ते एक काम चुनें और पूरा करें।'),
      ),
    _ => (
        const Named('Should I take this job offer?', 'क्या मुझे यह नौकरी लेनी चाहिए?'),
        const Named('Meera, this leans towards steady work more than a quick jump. Mercury, the planet of paperwork, is strong for you, so read the terms closely.',
            'मीरा, झुकाव जल्दी छलांग से ज़्यादा टिककर काम करने की ओर है। कागज़ात का ग्रह बुध आपके लिए मज़बूत है, इसलिए शर्तें ध्यान से पढ़ें।'),
        const Named('Get the role, pay and joining date in writing before you decide.', 'फ़ैसले से पहले काम, वेतन और जुड़ने की तारीख लिखित में लें।'),
      ),
  };
  final day = DateTime(trialStart.year, trialStart.month, trialStart.day + 13);
  return DecisionAnswer(
    choice: choice,
    question: question,
    messages: [first, second],
    whenLine: choice == 'job' ? const Named('A good date to talk it over', 'इस पर बात करने की अच्छी तारीख') : const Named('Your first good date to act', 'कदम उठाने की पहली अच्छी तारीख'),
    when: DecisionWhen(groups: [
      DecisionDates(task: 'job', days: [
        MuhurtaDay(
          date: day,
          rating: 'good',
          windows: [
            MuhurtaWindow(
                start: '09:30', end: '10:45', startAt: day.add(const Duration(hours: 9, minutes: 30)), endAt: day.add(const Duration(hours: 10, minutes: 45)), reasons: const []),
          ],
          avoid: const [],
        ),
      ]),
    ]),
  );
}
