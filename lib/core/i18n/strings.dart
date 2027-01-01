/// English and Hindi UI text. Keep both languages complete: a missing Hindi key falls back to English
/// and a test fails, so nothing ships half translated.
class Strings {
  const Strings(this.lang);
  final String lang; // 'en' or 'hi'

  bool get isHindi => lang == 'hi';

  static const _houseAreaEn = [
    'You',
    'Money and family',
    'Effort and courage',
    'Home and peace',
    'Creativity and romance',
    'Daily work and health',
    'Partnerships',
    'Sudden change',
    'Luck and journeys',
    'Career',
    'Gains and friends',
    'Rest and spending',
  ];
  static const _houseAreaHi = [
    'आप',
    'पैसा और परिवार',
    'मेहनत और हिम्मत',
    'घर और शांति',
    'रचनात्मकता और प्यार',
    'रोज़ का काम और सेहत',
    'साझेदारी',
    'अचानक बदलाव',
    'किस्मत और यात्रा',
    'करियर',
    'लाभ और दोस्त',
    'आराम और खर्च',
  ];

  /// The part of life a house covers, in a few plain words ("Partnerships" for house 7).
  String houseArea(int n) =>
      (isHindi ? _houseAreaHi : _houseAreaEn)[(n - 1).clamp(0, 11)];

  /// The same, with the house number for people who know it ("Partnerships · House 7").
  String houseAreaN(int n) =>
      '${houseArea(n)} · ${houseN.replaceAll('{n}', '$n')}';

  String _t(String key) => (_all[lang]?[key] ?? _all['en']![key]!);

  String special(String? key) => switch (key) {
        'special_ekadashi' => spEkadashi,
        'special_pradosh' => spPradosh,
        'special_sankashti' => spSankashti,
        'special_purnima' => spPurnima,
        _ => '',
      };
  String get homeWidget => _t('homeWidget');
  String get addWidget => _t('addWidget');
  String get widgetManual => _t('widgetManual');
  String get widgetAdded => _t('widgetAdded');
  String get widgetNotSeen => _t('widgetNotSeen');
  String get widgetSettingsLine => _t('widgetSettingsLine');
  String get widgetOpenSettings => _t('widgetOpenSettings');
  String get widgetSheetTitle => _t('widgetSheetTitle');
  String get widgetSheetLine => _t('widgetSheetLine');
  String get widgetSheetAdd => _t('widgetSheetAdd');
  String get widgetDayName => _t('widgetDayName');
  String get widgetPlanetsName => _t('widgetPlanetsName');
  String get widgetColourName => _t('widgetColourName');
  String get widgetSkip => _t('widgetSkip');
  String get widgetTravel => _t('widgetTravel');
  String get widgetHair => _t('widgetHair');
  String get forToday => _t('forToday');
  String get today => _t('today');
  String get calendar => _t('calendar');
  String get worshipToday => _t('worshipToday');
  String get didYouKnow => _t('didYouKnow');
  String get worshipSub => _t('worshipSub');
  String get japa => _t('japa');
  String get japaTap => _t('japaTap');
  String get japaDone => _t('japaDone');
  String get japaReset => _t('japaReset');
  String get colourOfDay => _t('colourOfDay');
  String get offeringOfDay => _t('offeringOfDay');
  String get worshipNote => _t('worshipNote');
  String get worshipReminder => _t('worshipReminder');
  String get worshipReminderNote => _t('worshipReminderNote');
  String get notifications => _t('notifications');
  String get inboxEmpty => _t('inboxEmpty');
  String get yesterday => _t('yesterday');
  String get open => _t('open');
  String get weekAhead => _t('weekAhead');
  String get weekTopic => _t('weekTopic');
  String get weekRest => _t('weekRest');
  String get weekUnlock => _t('weekUnlock');
  String get weekFullDay => _t('weekFullDay');
  String get weekScoreScale => _t('weekScoreScale');
  String get weekBestDay => _t('weekBestDay');
  String get weekBestTip => _t('weekBestTip');
  String get weekEasyTip => _t('weekEasyTip');
  String get weekTodayInFull => _t('weekTodayInFull');
  String get weekTomorrowInFull => _t('weekTomorrowInFull');
  String get weekGoodPlan => _t('weekGoodPlan');
  String get weekEasyPlan => _t('weekEasyPlan');
  String get weekSteadyPlan => _t('weekSteadyPlan');
  String get weekScoreDenominator => _t('weekScoreDenominator');
  String weekSpecialCaption(String date, String events) =>
      _t('weekSpecialCaption').replaceFirst('{date}', date).replaceFirst('{events}', events);
  String weekScore(int score) => _t('weekScore').replaceFirst('{n}', '$score');
  String weekLockedDays(int count) =>
      _t(count == 1 ? 'weekLockedDay' : 'weekLockedDays').replaceFirst('{n}', '$count');
  String get worshipTopic => _t('worshipTopic');
  String worshipTopicNote(String mantra, String meaning) =>
      _t('worshipTopicNote')
          .replaceAll('{m}', mantra)
          .replaceAll('{meaning}', meaning);
  String get muhurta => _t('muhurta');
  String muhurtaTopic(String task, String date) =>
      _t('muhurtaTopic').replaceAll('{task}', task).replaceAll('{date}', date);
  String get goodDay => _t('goodDay');
  String get easyDay => _t('easyDay');
  String get steadyDay => _t('steadyDay');
  String get fullMoon => _t('fullMoon');
  String get newMoon => _t('newMoon');
  String get festivals => _t('festivals');
  String get fastsTitle => _t('fastsTitle');
  String get fastsCardSub => _t('fastsCardSub');
  String get fastsPickLine => _t('fastsPickLine');
  String get fastsReminderNote => _t('fastsReminderNote');
  String get fastsUpcoming => _t('fastsUpcoming');
  String get fastsEmpty => _t('fastsEmpty');
  String get fastsParana => _t('fastsParana');
  String fastsAfterSunrise(String time) => _t('fastsAfterSunrise').replaceAll('{time}', time);
  String get fastsMoonrise => _t('fastsMoonrise');
  String get fastsPradoshKaal => _t('fastsPradoshKaal');
  String get fastsTraditionNote => _t('fastsTraditionNote');
  String get fastsKeptLabel => _t('fastsKeptLabel');
  String get fastsNoneKept => _t('fastsNoneKept');
  String fastName(String kind) => switch (kind) {
        'ekadashi' => spEkadashi,
        'pradosh' => spPradosh,
        'sankashti' => spSankashti,
        'purnima' => spPurnima,
        _ => kind,
      };
  String get quickReplyNotification => _t('quickReplyNotification');
  String get quickReplyNotificationNote => _t('quickReplyNotificationNote');
  String get dailyReminder => _t('dailyReminder');
  String get dailyReminderNote => _t('dailyReminderNote');
  String get reminderTime => _t('reminderTime');
  String get transitAlerts => _t('transitAlerts');
  String get transitAlertsNote => _t('transitAlertsNote');
  String get extraTips => _t('extraTips');
  String get extraTipsNote => _t('extraTipsNote');
  String get offers => _t('offers');
  String get offersNote => _t('offersNote');
  String get notifyDenied => _t('notifyDenied');
  String get spEkadashi => _t('special_ekadashi');
  String get spPradosh => _t('special_pradosh');
  String get spSankashti => _t('special_sankashti');
  String get spPurnima => _t('special_purnima');
  String get shukla => _t('shukla');
  String get krishna => _t('krishna');
  String get tomorrow => _t('tomorrow');
  String get horoscopeToday => _t('horoscopeToday');
  String get horoscopeTomorrow => _t('horoscopeTomorrow');
  String get buildingToday => _t('buildingToday');
  String get buildingTomorrow => _t('buildingTomorrow');
  String get chart => _t('chart');
  String get ask => _t('ask');
  String get me => _t('me');
  String get outOf5 => _t('outOf5');
  String get suitsToday => _t('suitsToday');
  String get goEasyOn => _t('goEasyOn');
  String get goodTime => _t('goodTime');
  String get goEasyTime => _t('goEasyTime');
  String get askWhy => _t('askWhy');
  String get timingWhy => _t('timingWhy');
  // The personal line on "Best time today".
  String get forYou => _t('forYou');
  String get forYouGoodTitle => _t('forYouGoodTitle');
  String get forYouNormalTitle => _t('forYouNormalTitle');
  String get forYouFinishTitle => _t('forYouFinishTitle');
  String forYouNames(String names) => _t('forYouNames').replaceAll('{names}', names);
  String get askTheGuide => _t('askTheGuide');
  String get whySuits => _t('whySuits');
  String get whyEasy => _t('whyEasy');
  String signCaption(String sign) =>
      _t('signCaption').replaceAll('{sign}', sign);
  String get headline1 => _t('headline1');
  String get headline2 => _t('headline2');
  String get headline3 => _t('headline3');
  String get headline4 => _t('headline4');
  String get headline5 => _t('headline5');
  String askAboutArea(String area) =>
      _t('askAboutArea').replaceAll('{area}', area);
  String areaLocked(String area) => _t('areaLocked').replaceAll('{area}', area);
  String get bestTimeToday => _t('bestTimeToday');
  String get bestTimeTomorrow => _t('bestTimeTomorrow');
  String get bestTimeThatDay => _t('bestTimeThatDay');
  String get dayLockedTitle => _t('dayLockedTitle');
  String get dayLockedBody => _t('dayLockedBody');
  String get nextWindow => _t('nextWindow');
  /// The day's one-line headline for a score of 1 to 5.
  String headline(int score) => _t('headline${score.clamp(1, 5)}');
  String opensIn(String t) => _t('opensIn').replaceAll('{t}', t);
  String get openNow => _t('openNow');
  String get unitHour => _t('unitHour');
  String get unitMin => _t('unitMin');
  String get remindBefore => _t('remindBefore');
  String reminderSetAt(String t) => _t('reminderSetAt').replaceAll('{t}', t);
  String get reminderNeedsAllow => _t('reminderNeedsAllow');
  String get noMoreToday => _t('noMoreToday');
  String get seeAll => _t('seeAll');
  String get allTimes => _t('allTimes');
  String get windowDone => _t('windowDone');
  String get windowNow => _t('windowNow');
  String get remindMe => _t('remindMe');
  String get reminderSet => _t('reminderSet');
  String get askAnything => _t('askAnything');
  String get dcPickAnother => _t('dcPickAnother');
  String get chLockHouse => _t('chLockHouse');
  String get chLockAspects => _t('chLockAspects');
  String get chMorePlanets => _t('chMorePlanets');
  String get chMoreLine => _t('chMoreLine');
  String get chPremiumTitle => _t('chPremiumTitle');
  String get chPremiumBody => _t('chPremiumBody');
  String get chYogasFree => _t('chYogasFree');
  String get chYogaLock => _t('chYogaLock');
  String get chHowTo => _t('chHowTo');
  String get chDashaLock => _t('chDashaLock');
  String get chTapPlanet => _t('chTapPlanet');
  String get showLess => _t('showLess');
  String get muLockedA => _t('muLockedA');
  String get muPreviewTitle => _t('muPreviewTitle');
  String get muPreviewTime => _t('muPreviewTime');
  String get muPreviewTimeLocked => _t('muPreviewTimeLocked');
  String get muPreviewBest => _t('muPreviewBest');
  String get muPreviewAhead => _t('muPreviewAhead');
  String get muPreviewPremium => _t('muPreviewPremium');
  String get muPreviewUnlock => _t('muPreviewUnlock');
  String get muPreviewEmpty => _t('muPreviewEmpty');
  String muPreviewMore(int count) =>
      _t(count == 1 ? 'muPreviewOneMore' : 'muPreviewMore').replaceFirst('{n}', '$count');
  String get muAnyDirection => _t('muAnyDirection');
  String muNextGoodDay(String task) => switch (task) {
        'travel' => _t('muNextGoodTravel'),
        'business' => _t('muNextGoodBusiness'),
        'vehicle' => _t('muNextGoodVehicle'),
        'housewarming' => _t('muNextGoodHousewarming'),
        _ => _t('muNextGoodProperty'),
      };
  String muPeriodOfDay(int hour) => _t(
        hour < 12
            ? 'muInMorning'
            : hour < 17
                ? 'muInAfternoon'
                : 'muInEvening',
      );
  String get muStillLocked => _t('muStillLocked');
  String get muBestMonthPrefix => _t('muBestMonthPrefix');
  String get muBestMonthWord => _t('muBestMonthWord');
  String get muBestMonthSuffix => _t('muBestMonthSuffix');
  String muTimeForDate(String date) => _t('muTimeForDate').replaceFirst('{d}', date);
  String get muLockedChoghadiyaRahu => _t('muLockedChoghadiyaRahu');
  String get askChartHint => _t('askChartHint');
  String get askSoundsHint => _t('askSoundsHint');
  String get askThisDate => _t('askThisDate');
  String get askThisDay => _t('askThisDay');
  String get askSkyHint => _t('askSkyHint');
  String get askDhruvAboutThis => _t('askDhruvAboutThis');
  String get askMyWeek => _t('askMyWeek');
  String windowSoonTitle(String label) =>
      _t('windowSoonTitle').replaceAll('{label}', label);
  String skySoonTitle(String title) =>
      _t('skySoonTitle').replaceAll('{title}', title);
  String get timesLocked => _t('timesLocked');
  String areaShort(String key, String fallback) =>
      (_all[lang]?['areaShort_$key'] ?? _all['en']!['areaShort_$key']) ??
      fallback;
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
  String get homeCity => _t('homeCity');
  String get chooseCity => _t('chooseCity');
  String get cityHelp => _t('cityHelp');
  String get searchCity => _t('searchCity');
  String get typeMore => _t('typeMore');
  String get noCity => _t('noCity');
  String get noBirthCity => _t('noBirthCity');
  String get didYouMean => _t('didYouMean');
  String get searchError => _t('searchError');
  String get useDefaultCity => _t('useDefaultCity');
  String get defaultCity => _t('defaultCity');
  String get changeCity => _t('changeCity');
  String get account => _t('account');
  String get preferences => _t('preferences');
  String get support => _t('support');
  String get helpDesk => _t('helpDesk');
  String get helpNoMail => _t('helpNoMail');
  String get helpSubject => _t('helpSubject');
  String get helpWriteAbove => _t('helpWriteAbove');
  String get helpName => _t('helpName');
  String get helpEmail => _t('helpEmail');
  String get helpDevice => _t('helpDevice');
  String get helpUserId => _t('helpUserId');
  String get remindersChannel => _t('remindersChannel');
  String get remindersChannelDescription => _t('remindersChannelDescription');
  String get signInTitle => _t('signInTitle');
  String get signInBody => _t('signInBody');
  String get continueGoogle => _t('continueGoogle');
  String get continueLabel => _t('continueLabel');
  String get chartScheme => _t('chartScheme');
  String get segCore => _t('segCore');
  String get segPlanets => _t('segPlanets');
  String get segDasha => _t('segDasha');
  String get wheelMoon => _t('wheelMoon');
  String get wheelStar => _t('wheelStar');
  String get wheelSun => _t('wheelSun');
  String get wheelElement => _t('wheelElement');
  String get wheelLagna => _t('wheelLagna');
  String get elFire => _t('elFire');
  String get elEarth => _t('elEarth');
  String get elAir => _t('elAir');
  String get elWater => _t('elWater');
  String get tagSun => _t('tagSun');
  String get tagMoon => _t('tagMoon');
  String get tagLagna => _t('tagLagna');
  String get inSign => _t('inSign');
  String get houseN => _t('houseN');
  String get retro => _t('retro');
  String get ownSign => _t('ownSign');
  String get exalted => _t('exalted');
  String get debilitated => _t('debilitated');
  String get runningPeriod => _t('runningPeriod');
  String get mahadasha => _t('mahadasha');
  String get antardasha => _t('antardasha');
  String get pratyantar => _t('pratyantar');
  String get untilDate => _t('untilDate');
  String get allPeriods => _t('allPeriods');
  String get schemeNorthNote => _t('schemeNorthNote');
  String get schemeSouthNote => _t('schemeSouthNote');
  String get planetLetters => _t('planetLetters');
  String get guideTitle => _t('guideTitle');
  String get guideNorth1 => _t('guideNorth1');
  String get guideSouth1 => _t('guideSouth1');
  String get guideNorth2 => _t('guideNorth2');
  String get guideSouth2 => _t('guideSouth2');
  String get guide3 => _t('guide3');
  String get guide4 => _t('guide4');
  String get guideH1 => _t('guideH1');
  String get guideH2 => _t('guideH2');
  String get guideH3 => _t('guideH3');
  String get guideH4 => _t('guideH4');
  String get chartRashi => _t('chartRashi');
  String get chartNavamsa => _t('chartNavamsa');
  String get navamsaNote => _t('navamsaNote');
  String get chartMoon => _t('chartMoon');
  String get chartSaptamsa => _t('chartSaptamsa');
  String get chartDashamsa => _t('chartDashamsa');
  String get moonNote => _t('moonNote');
  String get saptamsaNote => _t('saptamsaNote');
  String get dashamsaNote => _t('dashamsaNote');
  String get loveCardTitle => _t('loveCardTitle');
  String get loveTag => _t('loveTag');
  String get loveTitle => _t('loveTitle');
  String get loveWriting => _t('loveWriting');
  String get loveFailed => _t('loveFailed');
  String get schemeNorthMoon => _t('schemeNorthMoon');
  String get schemeSouthMoon => _t('schemeSouthMoon');
  String get schemeNorthOwn => _t('schemeNorthOwn');
  String get schemeSouthOwn => _t('schemeSouthOwn');
  String get guideNorthMoon1 => _t('guideNorthMoon1');
  String get guideSouthMoon1 => _t('guideSouthMoon1');
  String get loveAscendant => _t('loveAscendant');
  String get love7th => _t('love7th');
  String get tileSign => _t('tileSign');
  String get tileHouse => _t('tileHouse');
  String get loveNavamsa => _t('loveNavamsa');
  String get loveIn7th => _t('loveIn7th');
  String get loveReadingTitle => _t('loveReadingTitle');
  String get loveCompat => _t('loveCompat');
  String get matchTitle => _t('matchTitle');
  String get matchPick => _t('matchPick');
  String get matchAdd => _t('matchAdd');
  String get matchNeedsTime => _t('matchNeedsTime');
  String get matchFailed => _t('matchFailed');
  String get matchYou => _t('matchYou');
  String get matchPoints => _t('matchPoints');
  String get personTitle => _t('personTitle');
  String get familyTitle => _t('familyTitle');
  String get familyAdd => _t('familyAdd');
  String get familyOwnFirst => _t('familyOwnFirst');
  String get familyEmptyTitle => _t('familyEmptyTitle');
  String get familyEmptyBody => _t('familyEmptyBody');
  String get familyNoTime => _t('familyNoTime');
  String get familyNoCity => _t('familyNoCity');
  String get familyLoadFailed => _t('familyLoadFailed');
  String get familyEdit => _t('familyEdit');
  String get familyDelete => _t('familyDelete');
  String get familyDeleteTitle => _t('familyDeleteTitle');
  String get familyDeleteBody => _t('familyDeleteBody');
  String get familyDeleted => _t('familyDeleted');
  String get familyDeleteFailed => _t('familyDeleteFailed');
  String get familyLimit => _t('familyLimit');
  String get familyAddLead => _t('familyAddLead');
  String get familyRelationAsk => _t('familyRelationAsk');
  String get familyRelationChoose => _t('familyRelationChoose');
  String get familyRelationOptional => _t('familyRelationOptional');
  String get familyRelationMissing => _t('familyRelationMissing');
  String get familyNoTimeBox => _t('familyNoTimeBox');
  String get familyTimeNotKnown => _t('familyTimeNotKnown');
  String get familyNoTimeHint => _t('familyNoTimeHint');
  String get familyPickPlaceAgain => _t('familyPickPlaceAgain');
  String get whichMoonTheirTitle => _t('whichMoonTheirTitle');
  String get whichMoonTheirSub => _t('whichMoonTheirSub');
  String get nameFitsTheirs => _t('nameFitsTheirs');
  String get relationSpouse => _t('relationSpouse');
  String get relationMother => _t('relationMother');
  String get relationFather => _t('relationFather');
  String get relationSon => _t('relationSon');
  String get relationDaughter => _t('relationDaughter');
  String get relationBrother => _t('relationBrother');
  String get relationSister => _t('relationSister');
  String get relationGrandparent => _t('relationGrandparent');
  String get relationFriend => _t('relationFriend');
  String get relationOther => _t('relationOther');
  String get personName => _t('personName');
  String get personNameMissing => _t('personNameMissing');
  String get personNameMe => _t('personNameMe');
  String get planetsToday => _t('planetsToday');
  String get planetsTomorrow => _t('planetsTomorrow');
  String get planetYour => _t('planetYour');
  String get planetPlaced => _t('planetPlaced');
  String get planetsWriting => _t('planetsWriting');
  String get planetsFailed => _t('planetsFailed');
  String get shareCard => _t('shareCard');
  String get planetScore => _t('planetScore');
  String get dashaSubs => _t('dashaSubs');
  String get yogasTitle => _t('yogasTitle');
  String get yogasNone => _t('yogasNone');
  String get yogasEmptyTitle => _t('yogasEmptyTitle');
  String get yogasEmptyLine => _t('yogasEmptyLine');
  String get yogasAskChart => _t('yogasAskChart');
  String get yogasSeeDasha => _t('yogasSeeDasha');
  String get yogaKindYoga => _t('yogaKindYoga');
  String get yogaKindDosha => _t('yogaKindDosha');
  String get yogaKindPhase => _t('yogaKindPhase');
  String get strengthTitle => _t('strengthTitle');
  String get aspectsTitle => _t('aspectsTitle');
  String get aspectsText => _t('aspectsText');
  String get aspectsNone => _t('aspectsNone');
  String get readingsTitle => _t('readingsTitle');
  String get chartLagnaRow => _t('chartLagnaRow');
  String get matchSwap => _t('matchSwap');
  String get matchSummaryTitle => _t('matchSummaryTitle');
  String get matchSummaryWriting => _t('matchSummaryWriting');
  String get matchSummaryFailed => _t('matchSummaryFailed');
  String get matchStrongest => _t('matchStrongest');
  String get matchTalkAbout => _t('matchTalkAbout');
  String get matchReadMore => _t('matchReadMore');
  String get matchShareScore => _t('matchShareScore');
  String get matchShareFailed => _t('matchShareFailed');
  String get matchAskDhruv => _t('matchAskDhruv');
  String get matchAskThis => _t('matchAskThis');
  String get matchLooksAt => _t('matchLooksAt');
  String get matchScoreMeaning => _t('matchScoreMeaning');
  String get matchTryTogether => _t('matchTryTogether');
  String get matchOutOf => _t('matchOutOf');
  String get northStyle => _t('northStyle');
  String get southStyle => _t('southStyle');
  String get ascShort => _t('ascShort');
  String get lagnaWord => _t('lagnaWord');
  String get addBirthTime => _t('addBirthTime');
  String get chartNeedsTime => _t('chartNeedsTime');
  String get chartNeedsTimeBody => _t('chartNeedsTimeBody');
  String get yourMoonSign => _t('yourMoonSign');
  String get unknownTime => _t('unknownTime');
  String get phTime => _t('phTime');
  String get am => _t('am');
  String get pm => _t('pm');
  String get phPlace => _t('phPlace');
  String get placeHint => _t('placeHint');
  String get astroKnowTitle => _t('astroKnowTitle');
  String get astroKnowSub => _t('astroKnowSub');
  String get astroVedic => _t('astroVedic');
  String get astroVedicSub => _t('astroVedicSub');
  String get astroWestern => _t('astroWestern');
  String get astroWesternSub => _t('astroWesternSub');
  String get astroNotSure => _t('astroNotSure');
  String get astroNote => _t('astroNote');
  String get unknownPlace => _t('unknownPlace');
  String get unknownPlaceHint => _t('unknownPlaceHint');
  String get birthCountry => _t('birthCountry');
  String get chooseCountry => _t('chooseCountry');
  String get birthState => _t('birthState');
  String get chooseState => _t('chooseState');
  String get stateUnknown => _t('stateUnknown');
  String get searchList => _t('searchList');
  String get nothingFound => _t('nothingFound');
  String get addBirthCity => _t('addBirthCity');
  String get chartNeedsCity => _t('chartNeedsCity');
  String get chartNeedsCityBody => _t('chartNeedsCityBody');
  String get chartNeedsBoth => _t('chartNeedsBoth');
  String get chartNeedsBothBody => _t('chartNeedsBothBody');
  String get matchNeedsCity => _t('matchNeedsCity');
  String get unknownTimeHint => _t('unknownTimeHint');
  String get errTime => _t('errTime');
  String get whichMoonTitle => _t('whichMoonTitle');
  String get whichMoonSub => _t('whichMoonSub');
  String get nameFits => _t('nameFits');
  String get confirmSign => _t('confirmSign');
  String get launchTitle => _t('launchTitle');
  String get launchSub => _t('launchSub');
  String get legalLead => _t('legalLead');
  String get legalTerms => _t('legalTerms');
  String get legalAnd => _t('legalAnd');
  String get legalPrivacy => _t('legalPrivacy');
  String get legalTail => _t('legalTail');
  String get metaNote => _t('metaNote');
  String get pageLoadFailed => _t('pageLoadFailed');
  String get setupTitle => _t('setupTitle');
  String get setupSub => _t('setupSub');
  String get firstName => _t('firstName');
  String get lastName => _t('lastName');
  String get dob => _t('dob');
  String get gender => _t('gender');
  String get phFirst => _t('phFirst');
  String get phLast => _t('phLast');
  String get phDob => _t('phDob');
  String get genderHint => _t('genderHint');
  String get female => _t('female');
  String get male => _t('male');
  String get other => _t('other');
  String get saving => _t('saving');
  String get tryAgain => _t('tryAgain');
  String get errFirst => _t('errFirst');
  String get errLast => _t('errLast');
  String get errDobFuture => _t('errDobFuture');
  String get errDobOld => _t('errDobOld');
  String get errDobShort => _t('errDobShort');
  String get setupFailed => _t('setupFailed');
  String get pickBirthDate => _t('pickBirthDate');
  String get signInFailed => _t('signInFailed');
  String get signInNetwork => _t('signInNetwork');
  String get signOut => _t('signOut');
  String get signOutTitle => _t('signOutTitle');
  String get signOutBody => _t('signOutBody');
  String get deleteAccount => _t('deleteAccount');
  String get deleteTitle => _t('deleteTitle');
  String get deleteBody => _t('deleteBody');
  String get deleteConfirm => _t('deleteConfirm');
  String get cancel => _t('cancel');
  String get deleteFailed => _t('deleteFailed');
  String get consentTitle => _t('consentTitle');
  String get consentIntro => _t('consentIntro');
  String get consentPoint1 => _t('consentPoint1');
  String get consentPoint2 => _t('consentPoint2');
  String get consentPoint3 => _t('consentPoint3');
  String get consentPoint4 => _t('consentPoint4');
  String get understood => _t('understood');
  String get dataUseInfo => _t('dataUseInfo');
  String get birthTitle => _t('birthTitle');
  String get birthHelp => _t('birthHelp');
  String get birthDate => _t('birthDate');
  String get birthTime => _t('birthTime');
  String get birthPlace => _t('birthPlace');
  String get pickDate => _t('pickDate');
  String get pickTime => _t('pickTime');
  String get pickPlace => _t('pickPlace');
  String get save => _t('save');
  String get addBirth => _t('addBirth');
  String get addBirthBody => _t('addBirthBody');
  String get birthSaveFailed => _t('birthSaveFailed');
  String get birthIncomplete => _t('birthIncomplete');
  String get personalCard => _t('personalCard');
  String get yourBirth => _t('yourBirth');
  String get chartSignIn => _t('chartSignIn');
  String get chartNext => _t('chartNext');
  String get askSignIn => _t('askSignIn');
  String get askHint => _t('askHint');
  String get askClear => _t('askClear');
  String get askClearTitle => _t('askClearTitle');
  String get askClearBody => _t('askClearBody');
  String get askDisclaimer => _t('askDisclaimer');
  String get askSend => _t('askSend');
  String get askThinking => _t('askThinking');
  String get dhruv => _t('dhruv');
  String get dhruvSubtitle => _t('dhruvSubtitle');
  String get dhruvEarlierChat => _t('dhruvEarlierChat');
  String get dhruvLater => _t('dhruvLater');
  String get dhruvRate => _t('dhruvRate');
  String dhruvAfter(String time) => _t('dhruvAfter').replaceAll('{time}', time);
  String dhruvRepliesAfter(String time) =>
      _t('dhruvRepliesAfter').replaceAll('{time}', time);
  String dhruvNextDay(String time) =>
      _t('dhruvNextDay').replaceAll('{time}', time);
  String dhruvDatedTime(String time, String date) => _t('dhruvDatedTime')
      .replaceAll('{time}', time)
      .replaceAll('{date}', date);
  String get dhruvPremium => _t('dhruvPremium');
  String get dhruvBirth => _t('dhruvBirth');
  String get dhruvReport => _t('dhruvReport');
  String get dhruvReportSubject => _t('dhruvReportSubject');
  String get dhruvReportTitle => _t('dhruvReportTitle');
  String get dhruvReportSubtitle => _t('dhruvReportSubtitle');
  String get dhruvReportInaccurate => _t('dhruvReportInaccurate');
  String get dhruvReportOffensive => _t('dhruvReportOffensive');
  String get dhruvReportHarmful => _t('dhruvReportHarmful');
  String get dhruvReportOther => _t('dhruvReportOther');
  String get dhruvReportNoteHint => _t('dhruvReportNoteHint');
  String get dhruvReportThanks => _t('dhruvReportThanks');
  String get dhruvReportFailed => _t('dhruvReportFailed');
  String get offerTitle => _t('offerTitle');
  String get yes => _t('yes');
  String get no => _t('no');
  String get offerDone => _t('offerDone');
  String get offerFull => _t('offerFull');
  String get offerSeeList => _t('offerSeeList');
  String get offerFailed => _t('offerFailed');
  String get followupsTitle => _t('followupsTitle');
  String get followupsNote => _t('followupsNote');
  String get followupsOffers => _t('followupsOffers');
  String get followupsKept => _t('followupsKept');
  String get followupsEmpty => _t('followupsEmpty');
  String get followupsRemove => _t('followupsRemove');
  String get followupsRemoveTitle => _t('followupsRemoveTitle');
  String get followupsRemoveBody => _t('followupsRemoveBody');
  String get followupsRemoveFailed => _t('followupsRemoveFailed');
  String get dhruvOften => _t('dhruvOften');
  String get dhruvOftenNote => _t('dhruvOftenNote');
  String get dhruvOftenDaily => _t('dhruvOftenDaily');
  String get dhruvOftenImportant => _t('dhruvOftenImportant');
  String get dhruvOftenOff => _t('dhruvOftenOff');
  String get dhruvOftenFailed => _t('dhruvOftenFailed');
  String get voiceMic => _t('voiceMic');
  String get voiceMicStop => _t('voiceMicStop');
  String get voiceListening => _t('voiceListening');
  String get voiceMicDenied => _t('voiceMicDenied');
  String get voiceNoRecognizer => _t('voiceNoRecognizer');
  String get voiceFailed => _t('voiceFailed');
  String get voiceSpeak => _t('voiceSpeak');
  String get voiceStop => _t('voiceStop');
  String get voiceNoTts => _t('voiceNoTts');
  String get askDown => _t('askDown');
  String get askFailed => _t('askFailed');
  String get photoAttach => _t('photoAttach');
  String get photoCamera => _t('photoCamera');
  String get photoGallery => _t('photoGallery');
  String get photoRemove => _t('photoRemove');
  String get photoNotice => _t('photoNotice');
  String get photoFailed => _t('photoFailed');
  String get photoSent => _t('photoSent');
  String get openCompatibility => _t('openCompatibility');
  String get pressBackAgain => _t('pressBackAgain');
  String get rateApp => _t('rateApp');
  String get updateReadyRestart => _t('updateReadyRestart');
  String get updateRequiredTitle => _t('updateRequiredTitle');
  String get updateRequiredBody => _t('updateRequiredBody');
  String get updateRequiredButton => _t('updateRequiredButton');
  String askLeft(int n, {bool free = true}) =>
      _t(free ? 'askLeftFree' : 'askLeft').replaceAll('{n}', '$n');
  String scoreInline(int score) => lang == 'hi' ? '$outOf5 $score' : '$score/5';
  String get askAbout => _t('askAbout');
  String get askTry => _t('askTry');
  String askAboutChip(String label) =>
      _t('askAboutChip').replaceAll('{label}', label);

  /// The tappable first questions for a chat opened from a screen ([source] is the topic).
  List<String> askStarters(String source) => [
        for (var i = 1; i <= 3; i++)
          if (_all['en']!.containsKey('askSt_$source$i')) _t('askSt_$source$i'),
      ];
  String get premium => _t('premium');
  String get premiumSubtitle => _t('premiumSubtitle');
  String get close => _t('closeIt');
  String get payTitle => _t('payTitle');
  String get paySub => _t('paySub');
  String get payChoose => _t('payChoose');
  String get payWhat => _t('payWhat');
  String get payPeek => _t('payPeek');
  String get planFree => _t('planFree');
  String get planForever => _t('planForever');
  String get planPerMonth => _t('planPerMonth');
  String get planPerYear => _t('planPerYear');
  String get planBest => _t('planBest');
  String get colFree => _t('colFree');
  String get colPremium => _t('colPremium');
  String get rowAreas => _t('rowAreas');
  String get rowAreasMore => _t('rowAreasMore');
  String get rowTimes => _t('rowTimes');
  String get rowHoroscope => _t('rowHoroscope');
  String get rowReminders => _t('rowReminders');
  String get rowAsk => _t('rowAsk');
  String get rowCalendar => _t('rowCalendar');
  String get rowPlanets => _t('rowPlanets');
  String get rowMore => _t('rowMore');
  String get valTeaser => _t('valTeaser');
  String get valLimit => _t('valLimit');
  String get valFirstDay => _t('valFirstDay');
  String get valMore => _t('valMore');
  String get valSome => _t('valSome');
  String get valAll => _t('valAll');
  String get peekTimes => _t('peekTimes');
  String get peekTimesBody => _t('peekTimesBody');
  String get peekSky => _t('peekSky');
  String get peekSkyBody => _t('peekSkyBody');
  String planApprox(String price) => _t('planApprox').replaceAll('{price}', price);
  String get pricesUnavailable => _t('pricesUnavailable');
  String continueWith(String plan, String price) => _t('continueWith')
      .replaceAll('{plan}', plan)
      .replaceAll('{price}', price);
  String get startFreeTrial => _t('startFreeTrial');
  String trialPrice(int days, String price) =>
      _t(days == 1 ? 'trialPriceOne' : 'trialPrice')
          .replaceAll('{days}', '$days')
          .replaceAll('{price}', price);
  String get planMonthly => _t('planMonthly');
  String get planYearly => _t('planYearly');
  String saveYearly(int n) => _t('saveYearly').replaceAll('{n}', '$n');
  String get renewNote => _t('renewNote');
  String get subsUnavailable => _t('subsUnavailable');
  String get youArePremium => _t('youArePremium');
  String premiumRenews(String d) => _t('premiumRenews').replaceAll('{d}', d);
  String premiumEnds(String d) => _t('premiumEnds').replaceAll('{d}', d);
  String premiumTrialEnds(String d) =>
      _t('premiumTrialEnds').replaceAll('{d}', d);
  String get testStoreTitle => _t('testStoreTitle');
  String testStoreBody(String p, String plan) =>
      _t('testStoreBody').replaceAll('{p}', p).replaceAll('{plan}', plan);
  String get testCancel => _t('testCancel');
  String get testEnd => _t('testEnd');
  String get buy => _t('buy');
  String get notNow => _t('notNow');
  String get unlockPremium => _t('unlockPremium');
  String get readFull => _t('readFull');
  String get lockedDay => _t('lockedDay');
  String get seePremium => _t('seePremium');
  String get purchaseFailed => _t('purchaseFailed');
  String get paymentRefused => _t('paymentRefused');
  String get premiumActive => _t('premiumActive');
  String get skyTitle => _t('skyTitle');
  String get skyAhead => _t('skyAhead');
  String get skyRange => _t('skyRange');
  String get skyAll => _t('skyAll');
  String get skyRetro => _t('skyRetro');
  String get skySigns => _t('skySigns');
  String get skyMoon => _t('skyMoon');
  String get skyThisWeek => _t('skyThisWeek');
  String get skyKindIngress => _t('skyKindIngress');
  String get skyKindRetrograde => _t('skyKindRetrograde');
  String get skyKindDirect => _t('skyKindDirect');
  String get skyKindNew => _t('skyKindNew');
  String get skyKindFull => _t('skyKindFull');
  String get skyForYou => _t('skyForYou');
  String skyHouse(int n) => _t('skyHouse').replaceAll('{n}', '$n');
  String skyDays(int n) => _t('skyDays').replaceAll('{n}', '$n');
  String get skyNone => _t('skyNone');
  String get skyNeedProfile => _t('skyNeedProfile');
  String get skyLoadError => _t('skyLoadError');
  String get skyFromMoon => _t('skyFromMoon');
  String get solarTitle => _t('solarTitle');
  String get solarSubtitle => _t('solarSubtitle');
  String get solarLoadFailed => _t('solarLoadFailed');
  String get solarCityTitle => _t('solarCityTitle');
  String get solarCityFailed => _t('solarCityFailed');
  String get solarHomeTitle => _t('solarHomeTitle');
  String get solarHomeSubtitle => _t('solarHomeSubtitle');
  String get accountDeleted => _t('accountDeleted');
  String get freePlan => _t('freePlan');
  String get seeWhatPremiumAdds => _t('seeWhatPremiumAdds');
  String get muhurtaIntro => _t('muhurtaIntro');
  String get taskTravel => _t('taskTravel');
  String get taskBusiness => _t('taskBusiness');
  String get taskVehicle => _t('taskVehicle');
  String get taskHousewarming => _t('taskHousewarming');
  String get taskProperty => _t('taskProperty');
  String get dcCardTitle => _t('dcCardTitle');
  String get dcCardSub => _t('dcCardSub');
  String get dcTitle => _t('dcTitle');
  String get calOpenDay => _t('calOpenDay');
  String get calSeeDay => _t('calSeeDay');
  String get calTools => _t('calTools');
  String get dcShort => _t('dcShort');
  String get calUnlockDay => _t('calUnlockDay');
  String get calUnlockTitle => _t('calUnlockTitle');
  String get calUnlockLine => _t('calUnlockLine');
  String get calUnlockScores => _t('calUnlockScores');
  String get calTodayPrefix => _t('calTodayPrefix');
  String get calFastsTool => _t('calFastsTool');
  String get dcPlanning => _t('dcPlanning');
  String get dcWhich => _t('dcWhich');
  String get taskMarriage => _t('taskMarriage');
  String get taskCelebration => _t('taskCelebration');
  String get taskJob => _t('taskJob');
  String get taskStudy => _t('taskStudy');
  String get dcBest => _t('dcBest');
  String get dcGood => _t('dcGood');
  String get dcOkay => _t('dcOkay');
  String get dcAvoid => _t('dcAvoid');
  String get dcFullTitle => _t('dcFullTitle');
  String get dcFullLine => _t('dcFullLine');
  String get dcTaskLocked => _t('dcTaskLocked');
  String get dcTimes => _t('dcTimes');
  String get dcWhy => _t('dcWhy');
  String get dcBetter => _t('dcBetter');
  String get dcNote => _t('dcNote');
  String get dcTara => _t('dcTara');
  String get rateBest => _t('rateBest');
  String get rateGood => _t('rateGood');
  String get rateOkay => _t('rateOkay');
  String get rateAvoid => _t('rateAvoid');
  String get muhurtaLocked => _t('muhurtaLocked');
  String get muhurtaWhere => _t('muhurtaWhere');
  String get useHomeCity => _t('useHomeCity');
  String get directionOfTravel => _t('directionOfTravel');
  String get sounds => _t('sounds');
  String get sceneSleep => _t('sceneSleep');
  String get sceneSleepLine => _t('sceneSleepLine');
  String get sceneFocus => _t('sceneFocus');
  String get sceneFocusLine => _t('sceneFocusLine');
  String get sceneCalm => _t('sceneCalm');
  String get sceneCalmLine => _t('sceneCalmLine');
  String get whiteNoise => _t('whiteNoise');
  String get pinkNoise => _t('pinkNoise');
  String get breatheIn => _t('breatheIn');
  String get breatheOut => _t('breatheOut');
  String get timerOff => _t('timerOff');
  String minutesShort(int n) => _t('minutesShort').replaceAll('{n}', '$n');
  String get dirEast => _t('dirEast');
  String get dirSouth => _t('dirSouth');
  String get dirWest => _t('dirWest');
  String get dirNorth => _t('dirNorth');
  String get muhurtaMore => _t('muhurtaMore');
  String get muhurtaNone => _t('muhurtaNone');
  String get unlockAll => _t('unlockAll');
  String get featHoroscope => _t('featHoroscope');
  String get featPlanets => _t('featPlanets');
  String get featCalendar => _t('featCalendar');
  String get featMuhurta => _t('featMuhurta');
  String get featShubh => _t('featShubh');
  String get featAsk => _t('featAsk');
  String get unitMonth => _t('unitMonth');
  String get unitYear => _t('unitYear');
  String get natureGood => _t('natureGood');
  String get natureNeutral => _t('natureNeutral');
  String get natureBad => _t('natureBad');
  String get monthView => _t('monthView');
  String get bestForTitle => _t('bestForTitle');
  String get choghadiyaDay => _t('choghadiyaDay');
  String get slotsDay => _t('slotsDay');
  String get slotsNight => _t('slotsNight');
  String get specialTimes => _t('specialTimes');
  String sunriseSunset(String a, String b) =>
      _t('sunriseSunset').replaceAll('{a}', a).replaceAll('{b}', b);
  String get hourByHour => _t('hourByHour');
  String get showTonight => _t('showTonight');
  String get slotNow => _t('slotNow');
  String get slotVeryGood => _t('slotVeryGood');
  String get slotGood => _t('slotGood');
  String get slotSmallThings => _t('slotSmallThings');
  String get slotGoEasy => _t('slotGoEasy');
  String get slotNoNewStarts => _t('slotNoNewStarts');
  String get slotGoodFor => _t('slotGoodFor');
  String get slotAvoid => _t('slotAvoid');
  String get slotTraditionalTitle => _t('slotTraditionalTitle');
  String get askAboutThisTime => _t('askAboutThisTime');
  String get smallThingsTime => _t('smallThingsTime');
  String get fullPanchang => _t('fullPanchang');
  String get panchangTitle => _t('panchangTitle');
  /// (good for, better to avoid) for a kind of slot; null when there is nothing to avoid.
  (String, String?) slotAdvice(String kind) => (
        _t('slotFor$kind'),
        const {'NoNew', 'Easy'}.contains(kind) ? _t('slotNot$kind') : null,
      );
  /// "Rahu Kaal and Kaal choghadiya".
  String slotTraditional(List<String> cautions, String slot) {
    final last = _t('slotChoghadiya').replaceAll('{name}', slot);
    return cautions.isEmpty ? last : '${cautions.join(', ')} ${_t('andWord')} $last';
  }
  String get muhurtaNoWindow => _t('muhurtaNoWindow');
  String get muhurtaNoSunrise => _t('muhurtaNoSunrise');
  String get fifteenTitle => _t('fifteenTitle');
  String muhurtaOf(int n) => _t('muhurtaOf').replaceAll('{n}', '$n');
  List<String> get askSuggestions => [
        for (var i = 1; i <= 4; i++) _t('askSug$i'),
      ];
  String get notSet => _t('notSet');
  String get yourDay => _t('yourDay');
  String get exploreTitle => _t('exploreTitle');
  String get exploreFastFallbackTitle => _t('exploreFastFallbackTitle');
  String get exploreFastFallbackSub => _t('exploreFastFallbackSub');
  String get exploreWeekTitle => _t('exploreWeekTitle');
  String get exploreWeekSub => _t('exploreWeekSub');
  String get exploreMuhurtaTitle => _t('exploreMuhurtaTitle');
  String get exploreMuhurtaSub => _t('exploreMuhurtaSub');
  String get exploreDateCheckTitle => _t('exploreDateCheckTitle');
  String get exploreDateCheckSub => _t('exploreDateCheckSub');
  String get exploreMatchTitle => _t('exploreMatchTitle');
  String get exploreMatchSub => _t('exploreMatchSub');
  String get exploreYogasTitle => _t('exploreYogasTitle');
  String get exploreYogasSub => _t('exploreYogasSub');
  String get showMe => _t('showMe');
  String get bubblePremiumNote => _t('bubblePremiumNote');
  String get bubbleFastSoonSub => _t('bubbleFastSoonSub');
  String bubbleOnDate(String name, String date) => _t('bubbleOnDate').replaceAll('{name}', name).replaceAll('{date}', date);
  String get bubbleFestivalSub => _t('bubbleFestivalSub');
  String bubbleDashaTitle(String planet) => _t('bubbleDashaTitle').replaceAll('{planet}', planet);
  String get bubbleDashaSub => _t('bubbleDashaSub');
  String get bubbleSolarTitle => _t('bubbleSolarTitle');
  String get bubbleSolarSub => _t('bubbleSolarSub');
  String get bubbleMatchTitle => _t('bubbleMatchTitle');
  String get bubbleMatchSub => _t('bubbleMatchSub');
  String get bubbleWeekTitle => _t('bubbleWeekTitle');
  String get bubbleWeekSub => _t('bubbleWeekSub');
  String get bubbleMuhurtaTitle => _t('bubbleMuhurtaTitle');
  String get bubbleMuhurtaSub => _t('bubbleMuhurtaSub');
  String get bubbleDateCheckTitle => _t('bubbleDateCheckTitle');
  String get bubbleDateCheckSub => _t('bubbleDateCheckSub');
  String get bubbleYogasTitle => _t('bubbleYogasTitle');
  String get bubbleYogasSub => _t('bubbleYogasSub');
  String get bubbleDashaGenericTitle => _t('bubbleDashaGenericTitle');
  String get bubbleDashaGenericSub => _t('bubbleDashaGenericSub');
  String get bubbleSkyTitle => _t('bubbleSkyTitle');
  String get bubbleSkySub => _t('bubbleSkySub');
  String get bubbleWorshipTitle => _t('bubbleWorshipTitle');
  String get bubbleWorshipSub => _t('bubbleWorshipSub');
  String get bubbleSoundsTitle => _t('bubbleSoundsTitle');
  String get bubbleSoundsSub => _t('bubbleSoundsSub');
  String get bubbleVoiceTitle => _t('bubbleVoiceTitle');
  String get bubbleVoiceSub => _t('bubbleVoiceSub');
  String get bubblePhotoTitle => _t('bubblePhotoTitle');
  String get bubblePhotoSub => _t('bubblePhotoSub');
  String get notifMatchTitle => _t('notifMatchTitle');
  String get notifMatchBody => _t('notifMatchBody');
  String get notifMuhurtaTitle => _t('notifMuhurtaTitle');
  String get notifMuhurtaBody => _t('notifMuhurtaBody');
  String get notifDateCheckTitle => _t('notifDateCheckTitle');
  String get notifDateCheckBody => _t('notifDateCheckBody');
  String get notifYogasTitle => _t('notifYogasTitle');
  String get notifYogasBody => _t('notifYogasBody');
  String get notifSolarTitle => _t('notifSolarTitle');
  String get notifSolarBody => _t('notifSolarBody');
  String get matchThem => _t('matchThem');
  String get matchHeroTitle => _t('matchHeroTitle');
  String get matchHeroSubtitle => _t('matchHeroSubtitle');
  String get matchWhatChecked => _t('matchWhatChecked');
  String get matchPointsLabel => _t('matchPointsLabel');
  String get matchNeedDetailsLine => _t('matchNeedDetailsLine');
  String get matchAddDetails => _t('matchAddDetails');
  String get kootaGana => _t('kootaGana');
  String get kootaGanaDesc => _t('kootaGanaDesc');
  String get kootaBhakoot => _t('kootaBhakoot');
  String get kootaBhakootDesc => _t('kootaBhakootDesc');
  String get kootaNadi => _t('kootaNadi');
  String get kootaNadiDesc => _t('kootaNadiDesc');
  String get kootaMaitri => _t('kootaMaitri');
  String get kootaMaitriDesc => _t('kootaMaitriDesc');
  String get kootaYoni => _t('kootaYoni');
  String get kootaYoniDesc => _t('kootaYoniDesc');
  String get kootaTara => _t('kootaTara');
  String get kootaTaraDesc => _t('kootaTaraDesc');
  String get kootaVashya => _t('kootaVashya');
  String get kootaVashyaDesc => _t('kootaVashyaDesc');
  String get kootaVarna => _t('kootaVarna');
  String get kootaVarnaDesc => _t('kootaVarnaDesc');
  String get addPersonLead => _t('addPersonLead');
  String addPersonReady(String name) => _t('addPersonReady').replaceAll('{name}', name);
  String get personTheirName => _t('personTheirName');
  String get personNameHint => _t('personNameHint');
  String get pickCityHint => _t('pickCityHint');
  String get timeBirthHint => _t('timeBirthHint');
  String get savedPrivately => _t('savedPrivately');
  String get seeOurMatch => _t('seeOurMatch');
  String get decTitle => _t('decTitle');
  String get decSub => _t('decSub');
  String get decLove => _t('decLove');
  String get decLoveLine => _t('decLoveLine');
  String get decJob => _t('decJob');
  String get decJobLine => _t('decJobLine');
  String get decMoney => _t('decMoney');
  String get decMoneyLine => _t('decMoneyLine');
  String get decFamily => _t('decFamily');
  String get decFamilyLine => _t('decFamilyLine');
  String get decStudies => _t('decStudies');
  String get decStudiesLine => _t('decStudiesLine');
  String get decOther => _t('decOther');
  String get decOtherLine => _t('decOtherLine');
  String get decDate => _t('decDate');
  String get decDateLink => _t('decDateLink');
  String get decOtherTitle => _t('decOtherTitle');
  String get decOtherHint => _t('decOtherHint');
  String get decOtherNote => _t('decOtherNote');
  String get decOtherIdeas => _t('decOtherIdeas');
  String get decIdeaAbroad => _t('decIdeaAbroad');
  String get decIdeaHome => _t('decIdeaHome');
  String get decIdeaChart => _t('decIdeaChart');
  String get decAsk => _t('decAsk');
  String get decChange => _t('decChange');
  String get decYes => _t('decYes');
  String get decRewrite => _t('decRewrite');
  String get decUnreached => _t('decUnreached');
  String get decLoveTitle => _t('decLoveTitle');
  String get decSomeone => _t('decSomeone');
  String get decSomeoneLine => _t('decSomeoneLine');
  String get decSingle => _t('decSingle');
  String get decSingleLine => _t('decSingleLine');
  String get decTrouble => _t('decTrouble');
  String get decTroubleLine => _t('decTroubleLine');
  String get decGetAnswer => _t('decGetAnswer');
  String get decFailed => _t('decFailed');
  String get decWhen => _t('decWhen');
  String get decSeeDates => _t('decSeeDates');
  String get decNoDates => _t('decNoDates');
  String get decYourAnswer => _t('decYourAnswer');
  String get hardSub => _t('hardSub');
  String get hardSubscribe => _t('hardSubscribe');
  String get hardRenews => _t('hardRenews');
  String hardPaidTrial(int days, String cost) =>
      _t(days == 1 ? 'hardPaidTrialOne' : 'hardPaidTrial').replaceAll('{days}', '$days').replaceAll('{cost}', cost);
  String startPaidTrial(String cost) => _t('startPaidTrial').replaceAll('{cost}', cost);
  String paidTrialThen(int days, String cost, String price) => '${hardPaidTrial(days, cost)}, ${hardThenShort(price)}';
  String hardThenShort(String price) => _t('thenPrice').replaceAll('{price}', price);
  String paidTrialRenews(String d) => _t('paidTrialRenews').replaceAll('{d}', d);
  String get autopayNote => _t('autopayNote');
  String upiReceiver(String name) => _t('upiReceiver').replaceAll('{name}', name);
  String get cancelAutopay => _t('cancelAutopay');
  String get cancelAutopayTitle => _t('cancelAutopayTitle');
  String get cancelAutopayBody => _t('cancelAutopayBody');
  String get keepAutopay => _t('keepAutopay');
  String get cancelAutopayDone => _t('cancelAutopayDone');
  String get cancelAutopayFailed => _t('cancelAutopayFailed');
  String get videoMute => _t('videoMute');
  String get videoUnmute => _t('videoUnmute');
  String hardHeadline(String choice) => _t(switch (choice) {
        'marriage' => 'hardHeadMarriage',
        'job' => 'hardHeadJob',
        'money' => 'hardHeadMoney',
        'single' => 'hardHeadSingle',
        'trouble' => 'hardHeadTrouble',
        'family' => 'hardHeadFamily',
        'studies' => 'hardHeadStudies',
        _ => 'hardHeadDate',
      });
  String hardFree(int days) => _t(days == 1 ? 'hardFreeOne' : 'hardFree').replaceAll('{days}', '$days');
  String hardThen(String price) => _t('hardThen').replaceAll('{price}', price);
  String hardPerMonth(String price) => _t('hardPerMonth').replaceAll('{price}', price);

  static const supported = ['en', 'hi'];

  static const Map<String, Map<String, String>> _all = {
    'en': {
      'today': 'Today',
      'homeWidget': 'Home-screen widget',
      'addWidget': 'Add',
      'widgetSheetTitle': 'Your day on your home screen',
      'widgetSheetLine': 'See it without opening the app.',
      'widgetSheetAdd': 'Add to home screen',
      'widgetDayName': 'Your day',
      'widgetPlanetsName': 'Planets',
      'widgetColourName': 'Colour and more',
      'widgetSkip': 'Skip today',
      'widgetTravel': 'Travel',
      'widgetHair': 'Hair and nails',
      'forToday': 'For today',
      'widgetManual':
          'Press and hold an empty spot on your home screen, choose Widgets, then AstroDaily.',
      'widgetAdded': 'Added to your home screen',
      'widgetNotSeen':
          "Don't see it on your home screen? Press and hold an empty spot there, choose Widgets, then AstroDaily, and drag it on.",
      'widgetSettingsLine':
          'On some phones, "Home screen shortcuts" must be allowed in the app settings.',
      'widgetOpenSettings': 'Open app settings',
      'calendar': 'Calendar',
      'worshipToday': "Today's worship",
      'didYouKnow': 'Did you know?',
      'worshipSub': 'A mantra and japa for the day',
      'japa': 'Japa',
      'japaTap': 'Tap for each chant',
      'japaDone': '108 done',
      'japaReset': 'Start again',
      'colourOfDay': 'Colour of the day',
      'offeringOfDay': 'Traditional offering',
      'worshipNote':
          'Traditions differ by family and region. This is for reflection and devotion, not advice.',
      'worshipReminder': 'Worship reminder',
      'worshipReminderNote':
          'A morning message on the weekday, for example "Tuesday is Hanuman\'s day".',
      'notifications': 'Notifications',
      'inboxEmpty':
          'Nothing yet. Messages we send you will show here, so you can read one you missed.',
      'yesterday': 'Yesterday',
      'open': 'Open',
      'weekAhead': 'Your week ahead',
      'weekTopic': 'The week ahead',
      'weekRest': 'Which day is your best?',
      'weekUnlock': 'Unlock your week',
      'weekFullDay': 'See the full day',
      'weekScoreScale': 'Score out of 5',
      'weekBestDay': 'Best day',
      'weekBestTip': 'Plan what matters',
      'weekEasyTip': 'Keep it light',
      'weekTodayInFull': 'See today in full',
      'weekTomorrowInFull': 'See tomorrow in full',
      'weekGoodPlan': 'Make time for something important you want to get done.',
      'weekEasyPlan': 'Keep the day light by finishing what you started and leaving new plans for later.',
      'weekSteadyPlan': 'Stick with your usual plans and take things one step at a time.',
      'weekScoreDenominator': 'of 5',
      'weekSpecialCaption': '{date} is {events}',
      'weekScore': '{n} of 5',
      'weekLockedDay': '{n} more day is scored for your chart',
      'weekLockedDays': '{n} more days are scored for your chart',
      'worshipTopic': '{day} worship: {deity}',
      'worshipTopicNote': 'Mantra {m}. {meaning}',
      'muhurtaTopic': 'Muhurta for {task}, {date}',
      'goodDay': 'Good day',
      'easyDay': 'Go-easy day',
      'steadyDay': 'Steady day',
      'fullMoon': 'Full moon',
      'newMoon': 'New moon',
      'festivals': 'Festivals',
      'fastsTitle': 'Fasts & reminders',
      'fastsCardSub': 'Pick fasts for evening-before alerts & city timings',
      'fastsPickLine': 'Pick the fasts you keep. We’ll remind you the evening before.',
      'fastsReminderNote': 'Evening-before reminders follow Tips and reminders in Me.',
      'fastsUpcoming': 'Upcoming dates',
      'fastsEmpty': 'No matching fasts in the next 60 days.',
      'fastsParana': 'Parana',
      'fastsAfterSunrise': 'After {time} (Dwadashi ends early)',
      'fastsMoonrise': 'Moonrise',
      'fastsPradoshKaal': 'Pradosh Kaal',
      'fastsTraditionNote': 'Dates follow Smarta rules for your home city. Timings can vary by tradition and local panchang.',
      'fastsKeptLabel': 'Fasts I keep',
      'fastsNoneKept': 'None picked',
      'quickReplyNotification': 'Quick reply notification',
      'quickReplyNotificationNote': 'Keep a box in your notification bar to ask Dhruv anytime.',
      'dailyReminder': 'Daily reminder',
      'dailyReminderNote': 'Every morning, see how a planet affects your day.',
      'reminderTime': 'Reminder time',
      'transitAlerts': 'Planet change alerts',
      'transitAlertsNote':
          'A message when a planet changes sign or turns retrograde.',
      'extraTips': 'Tips and reminders',
      'extraTipsNote':
          'Birthday, Moon days, a Sunday look at your week, and an evening look at tomorrow. One a day at most.',
      'offers': 'Offers',
      'offersNote': 'Occasional notifications about Premium offers.',
      'notifyDenied':
          'To get alerts, allow notifications for AstroDaily in your phone settings.',
      'special_ekadashi': 'Ekadashi',
      'special_pradosh': 'Pradosh',
      'special_sankashti': 'Sankashti Chaturthi',
      'special_purnima': 'Purnima',
      'shukla': 'Shukla paksha',
      'krishna': 'Krishna paksha',
      'tomorrow': 'Tomorrow',
      'horoscopeToday': 'Your horoscope for today',
      'horoscopeTomorrow': 'Your horoscope for tomorrow',
      'buildingToday': 'Building your horoscope for today',
      'buildingTomorrow': 'Building your horoscope for tomorrow',
      'chart': 'Chart',
      'ask': 'Ask',
      'me': 'Me',
      'outOf5': 'OUT OF 5',
      'suitsToday': 'Suits today',
      'goEasyOn': 'Go easy on',
      'goodTime': 'Good time',
      'goEasyTime': 'Go easy',
      'askWhy': 'Ask why',
      'timingWhy': 'Why?',
      'forYou': 'For you',
      'forYouGoodTitle': 'Why today suits you',
      'forYouNormalTitle': 'Why today is a normal day',
      'forYouFinishTitle': 'Why today is better for finishing',
      'forYouNames': 'Traditional names: {names}',
      'askTheGuide': 'Ask Dhruv',
      'whySuits': 'Why does this suit me today?',
      'whyEasy': 'Why should I go easy on this today?',
      'signCaption': '{sign} · your Moon sign',
      'headline1': 'A slow day. Take it easy.',
      'headline2': 'A quiet day. Keep to routine.',
      'headline3': 'A steady day. Make steady progress.',
      'headline4': 'A good day. Make your move.',
      'headline5': 'A strong day. Go for it.',
      'areaShort_career': 'Career',
      'areaShort_money': 'Money',
      'areaShort_relationships': 'Love',
      'areaShort_health': 'Health',
      'areaShort_mind': 'Mind',
      'askAboutArea': 'Ask about {area}',
      'areaLocked': 'Unlock {area} with Premium',
      'bestTimeToday': 'Best time today',
      'bestTimeTomorrow': 'Best time tomorrow',
      'bestTimeThatDay': 'Best time that day',
      'dayLockedTitle': 'Plan the days ahead',
      'dayLockedBody': 'See the score, the best times and what to avoid for every day with Premium.',
      'nextWindow': 'Next',
      'opensIn': 'Opens in {t}',
      'openNow': 'Open now',
      'unitHour': 'h',
      'unitMin': 'min',
      'remindBefore': 'Remind me before it opens',
      'reminderSetAt': 'Reminder set for {t} ✓',
      'reminderNeedsAllow':
          'Turn on notifications in your phone settings to get reminders',
      'noMoreToday': 'No more good windows today',
      'seeAll': 'See all',
      'allTimes': 'All times',
      'windowDone': 'Done',
      'windowNow': 'Now',
      'remindMe': 'Remind me',
      'reminderSet': 'Reminder set ✓',
      'askAnything': 'Ask Dhruv…',
      'dcPickAnother': 'Pick another date',
      'chLockHouse': 'Read what it means for your life',
      'chLockAspects': 'See what it influences',
      'chMorePlanets': '{n} more planets',
      'chMoreLine': 'Full readings: Premium',
      'chPremiumTitle': 'Your full chart reading',
      'chPremiumBody': 'Every planet in every house, all four divisional charts, all yogas, every Dasha period and charts for family.',
      'chYogasFree': '{n} found · 1 free to read',
      'chYogaLock': 'Read every yoga',
      'chHowTo': 'How to read this chart',
      'chDashaLock': 'See what each sub-period brings',
      'chTapPlanet': 'Tap a planet to read it.',
      'showLess': 'Show less',
      'muLockedA': 'The best time for your task, every day',
      'muPreviewTitle': 'Your next good day · free',
      'muPreviewTime': 'Best time',
      'muPreviewTimeLocked': 'Best time is part of Premium',
      'muPreviewBest': 'A “Best” day is coming',
      'muPreviewAhead': 'In the next 30 days',
      'muPreviewPremium': 'Also in Premium',
      'muPreviewUnlock': 'Unlock all good days',
      'muPreviewEmpty': 'We didn’t find a good day for this in the next 30 days.',
      'muPreviewOneMore': '1 more good day',
      'muPreviewMore': '{n} more good days',
      'muAnyDirection': 'Any direction',
      'muNextGoodTravel': 'Your next good day to travel',
      'muNextGoodBusiness': 'Your next good day for work or business',
      'muNextGoodVehicle': 'Your next good day for a vehicle',
      'muNextGoodHousewarming': 'Your next good day for housewarming',
      'muNextGoodProperty': 'Your next good day for property',
      'muInMorning': 'in the morning',
      'muInAfternoon': 'in the afternoon',
      'muInEvening': 'in the evening',
      'muStillLocked': 'Still locked',
      'muBestMonthPrefix': 'A “',
      'muBestMonthWord': 'Best',
      'muBestMonthSuffix': '” day this month',
      'muTimeForDate': 'Time for {d}',
      'muLockedChoghadiyaRahu': 'Choghadiya and Rahu Kaal',
      'askChartHint': 'Ask about your chart…',
      'askSoundsHint': 'Ask for a sound or a mantra…',
      'askThisDate': 'Ask about this date…',
      'askThisDay': 'Ask about this day…',
      'askSkyHint': 'Ask about the sky ahead…',
      'askDhruvAboutThis': 'Ask Dhruv about this',
      'askMyWeek': 'Ask about my week…',
      'windowSoonTitle': '{label} opens in 15 min',
      'skySoonTitle': '{title} today',
      'timesLocked': 'See every good time with Premium',
      'panchang': 'Panchang',
      'tithi': 'Tithi',
      'nakshatra': 'Nakshatra',
      'yoga': 'Yoga',
      'chooseMoonSign': 'Choose your Moon sign',
      'moonSignHelp':
          'Your Moon sign (rashi) shapes your daily guidance. You can change it any time.',
      'moonSign': 'Moon sign',
      'language': 'Language',
      'retry': 'Try again',
      'loadError': 'Could not load today. Check your connection and try again.',
      'signInNeeded': 'Sign in to continue',
      'comingSoon': 'Coming soon',
      'chartSoon':
          'Your birth chart will appear here once you add your birth details.',
      'askSoon': 'Ask Dhruv about your day and chart. Sign-in comes first.',
      'about': 'For reflection only. Not medical, legal or financial advice.',
      'englishWording': 'Some lines are shown in English for now.',
      'theme': 'Night',
      'homeCity': 'Home city',
      'chooseCity': 'Where do you currently live?',
      'cityHelp':
          'This helps in getting correct information about sunrise and sunset.',
      'searchCity': 'Search your city',
      'typeMore': 'Type at least two letters.',
      'noCity': 'No city found. Try another spelling, or the nearest big city.',
      'noBirthCity': "Can't find it? Choose the nearest big city. Your result will be almost the same.",
      'didYouMean': 'Did you mean?',
      'searchError': 'Could not search. Check your connection and try again.',
      'useDefaultCity': 'Use New Delhi instead',
      'defaultCity': 'New Delhi',
      'changeCity': 'Change city',
      'account': 'Account',
      'preferences': 'Preferences',
      'support': 'Support',
      'helpDesk': 'Help desk',
      'helpNoMail': 'No email app found. Write to support@astrodaily.co.in.',
      'helpSubject': 'Help/Support',
      'helpWriteAbove': '(Please write your question above this line)',
      'helpName': 'Name',
      'helpEmail': 'Email',
      'helpDevice': 'Device',
      'helpUserId': 'User ID',
      'remindersChannel': 'Reminders',
      'remindersChannelDescription':
          'Good times and sky events you asked to be reminded of',
      'signInTitle': 'Sign in',
      'signInBody':
          'Sign in to get a personal chart, daily messages and Dhruv. Your Moon sign and city stay on this phone until you do.',
      'continueGoogle': 'Continue with Google',
      'continueLabel': 'Continue',
      'chartScheme': 'Chart scheme',
      'segCore': 'Core',
      'segPlanets': 'Planets',
      'segDasha': 'Dasha',
      'wheelMoon': 'Moon sign',
      'wheelStar': 'Birth star',
      'wheelSun': 'Sun sign',
      'wheelElement': 'Element',
      'wheelLagna': 'Lagna',
      'elFire': 'Fire',
      'elEarth': 'Earth',
      'elAir': 'Air',
      'elWater': 'Water',
      'tagSun': 'Ego, life purpose',
      'tagMoon': 'Emotional needs',
      'tagLagna': 'Appearance',
      'inSign': '{p} in {s}',
      'houseN': 'House {n}',
      'retro': 'Retro',
      'ownSign': 'Own sign',
      'exalted': 'Exalted',
      'debilitated': 'Debilitated',
      'runningPeriod': 'Running period',
      'mahadasha': 'Main period',
      'antardasha': 'Sub-period',
      'pratyantar': 'Sub-sub-period',
      'untilDate': 'until {d}',
      'allPeriods': 'All main periods',
      'schemeNorthNote':
          'North Indian: the houses stay fixed and the signs move. House 1, your Lagna, is the top diamond.',
      'schemeSouthNote':
          'South Indian: the signs stay fixed and the houses move. Your Lagna sign is the box marked Asc.',
      'planetLetters': 'Planet letters',
      'guideTitle': 'How to read your chart',
      'guideNorth1':
          'The top diamond is house 1. Count the other houses anticlockwise from it.',
      'guideSouth1':
          'The box marked Asc is house 1. Count the other houses clockwise from it.',
      'guideNorth2':
          'The bright number in each house is the house. The small grey number is its sign, from 1 (Aries) to 12 (Pisces).',
      'guideSouth2':
          'The boxes never move: Pisces is top left, then the signs run clockwise. The bright number in a box is its house.',
      'guide3':
          'The letters are the planets sitting in that house. (R) means the planet is retrograde.',
      'guide4':
          'A planet speaks through the house it sits in and its sign. Open the Planets list on the Chart tab for what each one means.',
      'guideH1': '1. Find your Lagna',
      'guideH2': '2. Read the numbers',
      'guideH3': '3. Find the planets',
      'guideH4': '4. Put it together',
      'chartRashi': 'Birth chart',
      'chartNavamsa': 'Navamsa',
      'navamsaNote':
          'Navamsa (D9) splits every sign into nine parts. It is read for marriage, partnerships and the inner strength of each planet. You read it the same way, but it has its own Lagna.',
      'chartMoon': 'Moon chart',
      'chartSaptamsa': 'D7 Children',
      'chartDashamsa': 'D10 Career',
      'moonNote':
          'The Moon chart uses the same planets and signs, but counts from your Moon sign instead of your Lagna. It shows how things feel to you inside.',
      'saptamsaNote':
          'D7 (Saptamsa) splits every sign into seven parts. It is read for children and the family you build. You read it the same way, but it has its own Lagna.',
      'dashamsaNote':
          'D10 (Dashamsa) splits every sign into ten parts. It is read for career and standing in the world. You read it the same way, but it has its own Lagna.',
      'loveCardTitle': 'Find your soulmate',
      'loveTag': 'Based on your chart',
      'loveTitle': 'Love and partnership',
      'loveWriting': 'Reading your chart…',
      'loveFailed': 'We could not write your reading just now.',
      'schemeNorthMoon':
          'North Indian: the houses stay fixed and the signs move. House 1, your Moon sign, is the top diamond.',
      'schemeSouthMoon':
          'South Indian: the signs stay fixed and the houses move. Your Moon sign is the highlighted box, house 1.',
      'schemeNorthOwn':
          'North Indian: the houses stay fixed and the signs move. House 1, this chart\'s own Lagna, is the top diamond.',
      'schemeSouthOwn':
          'South Indian: the signs stay fixed and the houses move. This chart\'s own Lagna sign is the box marked Asc.',
      'guideNorthMoon1':
          'The top diamond is house 1, your Moon sign. Count the other houses anticlockwise from it.',
      'guideSouthMoon1':
          'The highlighted box is house 1, your Moon sign. Count the other houses clockwise from it.',
      'loveAscendant': '{s} Ascendant',
      'love7th': '7th house',
      'tileSign': 'Sign',
      'tileHouse': 'House',
      'loveNavamsa': 'Navamsa Lagna',
      'loveIn7th': 'In your 7th house',
      'loveReadingTitle': 'Your reading',
      'loveCompat': 'Check compatibility',
      'matchTitle': 'Compatibility',
      'matchPick': 'Choose a person',
      'matchAdd': 'Add a person',
      'matchNeedsTime': 'Needs birth time',
      'matchFailed': 'We could not work out the match just now.',
      'matchYou': 'You',
      'matchPoints': '{p} of {m}',
      'personTitle': 'Add a person',
      'familyTitle': 'My family',
      'familyAdd': 'Add',
      'familyOwnFirst': 'First add your own birth details. Then add your family.',
      'familyEmptyTitle': 'No one added yet',
      'familyEmptyBody': 'Add your family and keep their birth details in one place, for charts and matching.',
      'familyNoTime': 'Birth time not added',
      'familyNoCity': 'Birth city not added',
      'familyLoadFailed': 'Could not load your family. Check your connection and try again.',
      'familyEdit': 'Edit details',
      'familyDelete': 'Delete',
      'familyDeleteTitle': 'Delete {name}?',
      'familyDeleteBody': 'Their birth details, chart and match results will be deleted. Your chats with Dhruv stay.',
      'familyDeleted': '{name} deleted',
      'familyDeleteFailed': 'Could not delete. Try again.',
      'familyLimit': 'You can save up to {n} people, including you. Delete someone to add another.',
      'familyAddLead': 'Add their birth details',
      'familyRelationAsk': 'How are they related to you?',
      'familyRelationChoose': 'Choose',
      'familyRelationOptional': 'Optional',
      'familyRelationMissing': 'Choose how they are related to you.',
      'familyNoTimeBox': 'I don\'t know the birth time',
      'familyTimeNotKnown': 'Not known',
      'familyNoTimeHint': 'Their Moon sign will come from the birth date. A full chart and matching need the time.',
      'familyPickPlaceAgain': 'Pick the birth place again.',
      'whichMoonTheirTitle': 'Which is {name}\'s Moon sign?',
      'whichMoonTheirSub': 'On {date} the Moon moved from one sign to the next, and without a birth time we cannot tell which {name} was born under.',
      'nameFitsTheirs': 'Fits their name “{s}”',
      'relationSpouse': 'Spouse',
      'relationMother': 'Mother',
      'relationFather': 'Father',
      'relationSon': 'Son',
      'relationDaughter': 'Daughter',
      'relationBrother': 'Brother',
      'relationSister': 'Sister',
      'relationGrandparent': 'Grandparent',
      'relationFriend': 'Friend',
      'relationOther': 'Other',
      'personName': 'Name',
      'personNameMissing': 'Enter a name.',
      'personNameMe': 'Choose a name other than Me.',
      'planetsToday': 'Your planets today',
      'planetsTomorrow': 'Your planets tomorrow',
      'planetYour': 'YOUR {p}',
      'planetPlaced': 'in {s} · {h}',
      'planetsWriting': 'Reading your planets…',
      'planetsFailed': 'We could not write your planet cards just now.',
      'shareCard': 'Share this card',
      'planetScore': '{n} out of 5',
      'dashaSubs': 'Sub-periods',
      'yogasTitle': 'Yogas and doshas',
      'yogasNone': 'None of the common yogas or doshas show up in this chart.',
      'yogasEmptyTitle': 'No major yogas or doshas',
      'yogasEmptyLine': 'None of the common ones we check appear in this chart. That isn’t a bad sign.',
      'yogasAskChart': 'Ask Dhruv about this chart',
      'yogasSeeDasha': 'See dasha periods',
      'yogaKindYoga': 'Yoga',
      'yogaKindDosha': 'Dosha',
      'yogaKindPhase': 'Phase',
      'strengthTitle': 'Strength',
      'aspectsTitle': 'Looks at',
      'aspectsText': 'It looks at houses {h}, where these stand: {p}.',
      'aspectsNone': 'It looks at houses {h}, where no planet stands.',
      'readingsTitle': 'Planets in this chart',
      'chartLagnaRow': 'First house',
      'matchSwap': 'Swap',
      'matchSummaryTitle': 'In words',
      'matchSummaryWriting': 'Writing the summary…',
      'matchSummaryFailed': 'We could not write the summary just now.',
      'matchStrongest': 'Strongest',
      'matchTalkAbout': 'Talk about',
      'matchReadMore': 'Read more',
      'matchShareScore': 'Share our score',
      'matchShareFailed': 'The score card could not be shared. Try again.',
      'matchAskDhruv': 'Ask Dhruv',
      'matchAskThis': 'Ask Dhruv about this',
      'matchLooksAt': 'What it looks at',
      'matchScoreMeaning': 'What {score} means',
      'matchTryTogether': 'One thing to try',
      'matchOutOf': 'of {max}',
      'northStyle': 'North',
      'southStyle': 'South',
      'ascShort': 'Asc',
      'lagnaWord': 'Lagna',
      'addBirthTime': 'Add your birth time',
      'chartNeedsTime': 'The full chart needs your birth time',
      'chartNeedsTimeBody':
          'Without it we cannot place your lagna, houses or running period.',
      'yourMoonSign': 'Your Moon sign',
      'unknownTime': 'I don\'t know my birth time',
      'phTime': 'HH : MM',
      'am': 'AM',
      'pm': 'PM',
      'phPlace': 'Search city or town',
      'placeHint': 'Used for your ascendant and time zone.',
      'astroKnowTitle': 'Which astrology do you follow?',
      'astroKnowSub': 'AstroDaily uses Vedic astrology from India, based on your Moon sign.',
      'astroVedic': 'Vedic (Indian)',
      'astroVedicSub': 'By your Moon sign',
      'astroWestern': 'Western',
      'astroWesternSub': 'By your Sun sign',
      'astroNotSure': "I'm not sure",
      'astroNote': 'Your sign here may differ from the one you know. Both are normal.',
      'unknownPlace': "I don't know my birth place",
      'unknownPlaceHint': 'Without the city we cannot show your rising sign or houses. You can add it later.',
      'birthCountry': 'Country of birth',
      'chooseCountry': 'Choose country',
      'birthState': 'State, if you know it',
      'chooseState': 'Choose state',
      'stateUnknown': "I don't know",
      'searchList': 'Search',
      'nothingFound': 'Nothing found.',
      'addBirthCity': 'Add your birth city',
      'chartNeedsCity': 'The full chart needs your birth city',
      'chartNeedsCityBody':
          'Without the city we cannot place your lagna, houses or running period.',
      'chartNeedsBoth': 'The full chart needs your birth time and city',
      'chartNeedsBothBody':
          'Without them we cannot place your lagna, houses or running period.',
      'matchNeedsCity': 'Needs birth city',
      'unknownTimeHint':
          'We will suggest your Moon sign from your birth date and name.',
      'errTime': 'Enter a valid time, for example 07 : 45.',
      'whichMoonTitle': 'Which is your Moon sign?',
      'whichMoonSub':
          'On {date} the Moon moved from one sign to the next, and without a birth time we cannot tell which you were born under.',
      'nameFits': 'Fits your name “{s}”',
      'confirmSign': 'Confirm {sign}',
      'launchTitle': 'Twelve signs. One for you.',
      'launchSub':
          'Sign in for a daily card made for your Moon sign and birth chart.',
      'legalLead': 'By continuing you agree to our ',
      'legalTerms': 'Terms and Conditions',
      'legalAnd': ' and ',
      'legalPrivacy': 'Privacy Policy',
      'legalTail': '.',
      'metaNote':
          'We tell Meta about app installs, opens and trial starts, with your advertising ID, to measure our ads. ',
      'pageLoadFailed': 'Could not load this page. Check your connection.',
      'setupTitle': 'Tell us a little about you',
      'setupSub': 'Your birth date sets your Moon sign and today\'s card.',
      'firstName': 'First name',
      'lastName': 'Last name',
      'dob': 'Date of birth',
      'gender': 'Gender',
      'phFirst': 'Your first name',
      'phLast': 'Your last name',
      'phDob': 'DD / MM / YYYY',
      'genderHint': 'Optional. Prefer not to say is fine.',
      'female': 'Female',
      'male': 'Male',
      'other': 'Other',
      'saving': 'Saving',
      'tryAgain': 'Try again',
      'errFirst': 'Enter your first name.',
      'errLast': 'Enter your last name.',
      'errDobFuture': 'Birth date cannot be in the future.',
      'errDobOld': 'Enter a valid birth date.',
      'errDobShort': 'Enter the full date as DD / MM / YYYY.',
      'setupFailed': 'Could not save. Check your connection and try again.',
      'pickBirthDate': 'Choose your birth date',
      'signInFailed': 'Could not sign in. Please try again.',
      'signInNetwork': 'No connection. Check your internet and try again.',
      'signOut': 'Sign out',
      'signOutTitle': 'Sign out?',
      'signOutBody': 'You can sign in again any time.',
      'deleteAccount': 'Delete my account',
      'deleteTitle': 'Delete your account?',
      'deleteBody':
          'This permanently removes your account, birth details, chats and settings from our servers. It cannot be undone. It does not cancel a Google Play subscription: cancel that in Google Play first.',
      'deleteConfirm': 'Delete everything',
      'cancel': 'Cancel',
      'deleteFailed': 'Could not delete the account. Please try again.',
      'consentTitle': 'Before we begin',
      'consentIntro':
          'AstroDaily works with personal details. Here is what that means.',
      'consentPoint1':
          'We keep your Google sign-in details, your birth details and your chat messages so the app can work for you.',
      'consentPoint2':
          'Your chat messages, with a short summary of your chart and day and, if you ask about compatibility, the Moon signs and match scores of your saved people (never your name, email or birth date), are processed by Google Gemini to write answers. If you attach a photo in a chat, the photo is sent to Google Gemini to answer that message and is not saved.',
      'consentPoint3':
          'Nobody else sees your birth details. We do not sell data and we show no ads in the app. After you sign in and agree, we tell Meta (Facebook) when the app is installed or opened and when a free trial starts, with your phone\'s advertising ID, to measure our own ads. This stops when you sign out.',
      'consentPoint4':
          'You can delete your account and everything in it at any time from the Me tab.',
      'understood': 'I understood',
      'dataUseInfo': 'How we use your data',
      'birthTitle': 'Your birth details',
      'birthHelp':
          'Your chart is worked out from the date, exact time and place you were born. Family members can tell you the time if you are not sure.',
      'birthDate': 'Date of birth',
      'birthTime': 'Time of birth',
      'birthPlace': 'Place of birth',
      'pickDate': 'Choose date',
      'pickTime': 'Choose time',
      'pickPlace': 'Choose place',
      'save': 'Save',
      'addBirth': 'Add your birth details',
      'addBirthBody': 'Get a personal daily card based on your own chart.',
      'birthSaveFailed': 'Could not save. Check the details and try again.',
      'birthIncomplete': 'Please choose the date, time and place.',
      'personalCard': 'Personal',
      'yourBirth': 'Born',
      'chartSignIn': 'Sign in and add your birth details to see your chart.',
      'chartNext': 'Your birth chart view is the next thing we are building.',
      'askSignIn': 'Sign in to ask Dhruv about your day and chart.',
      'askHint': 'Ask about your day or chart',
      'dhruv': 'Dhruv',
      'dhruvSubtitle': 'AI astrologer',
      'dhruvEarlierChat': 'Chat with Dhruv',
      'dhruvLater': "Let's continue a bit later",
      'dhruvRate': 'Give me a moment and try again',
      'dhruvAfter': "Let's continue after {time}",
      'dhruvRepliesAfter': 'Questions after {time}',
      'dhruvNextDay': '{time} tomorrow',
      'dhruvDatedTime': '{time} on {date}',
      'dhruvPremium': 'More questions a day',
      'dhruvBirth': 'Add your birth details to start chatting with Dhruv.',
      'dhruvReport': 'Report',
      'dhruvReportSubject': 'Report a Dhruv reply',
      'dhruvReportTitle': 'Report this reply',
      'dhruvReportSubtitle': 'Tell us what is wrong with this reply.',
      'dhruvReportInaccurate': 'Inaccurate or misleading',
      'dhruvReportOffensive': 'Offensive or disrespectful',
      'dhruvReportHarmful': 'Unsafe or harmful',
      'dhruvReportOther': 'Other',
      'dhruvReportNoteHint': 'Add details (optional)',
      'dhruvReportThanks': 'Thank you. Your report has been sent.',
      'dhruvReportFailed': 'Could not send the report. Please try again.',
      'offerTitle': 'Shall I ask how it went?',
      'yes': 'Yes',
      'no': 'No',
      'offerDone': 'Okay, I will ask you how it went.',
      'offerFull': 'I already have 10 events to ask about. Remove one, then tap Yes.',
      'offerSeeList': 'See my events',
      'offerFailed': 'That did not save. Please try again.',
      'followupsTitle': 'Events you told Dhruv',
      'followupsNote': 'Dhruv can ask you how these went. Remove any you do not want.',
      'followupsOffers': 'Waiting for your answer',
      'followupsKept': 'You said yes to these',
      'followupsEmpty': 'Nothing here now. When you tell Dhruv about an important day, he can ask you later how it went.',
      'followupsRemove': 'Remove',
      'followupsRemoveTitle': 'Remove this event?',
      'followupsRemoveBody': 'Dhruv will not ask you about it.',
      'followupsRemoveFailed': 'It could not be removed. Please try again.',
      'dhruvOften': 'How often Dhruv starts a chat',
      'dhruvOftenNote': 'Worship and fast reminders keep their own switches.',
      'dhruvOftenDaily': 'Daily',
      'dhruvOftenImportant': 'Only important',
      'dhruvOftenOff': 'Off',
      'dhruvOftenFailed': 'That did not save, so your earlier choice is back. Please try again.',
      'voiceMic': 'Voice input',
      'voiceMicStop': 'Stop listening',
      'voiceListening': 'Listening…',
      'voiceMicDenied':
          'Allow microphone access in your phone settings to dictate to Dhruv.',
      'voiceNoRecognizer':
          'Speech recognition is not available on this phone.',
      'voiceFailed': 'Could not hear clearly. Please try again.',
      'voiceSpeak': 'Read aloud',
      'voiceStop': 'Stop reading',
      'voiceNoTts':
          'No voice is installed for this language on your phone.',
      'askClear': 'Clear chat',
      'askClearTitle': 'Clear this chat?',
      'askClearBody':
          'The messages will be deleted and the next chat starts fresh.',
      'askDisclaimer':
          'For reflection only. Not medical, legal or financial advice.',
      'askSend': 'Send',
      'askThinking': 'Thinking…',
      'askDown': 'Dhruv is not available right now. Please try again shortly.',
      'askFailed': 'That did not go through. Please try again.',
      'photoAttach': 'Attach photo',
      'photoCamera': 'Camera',
      'photoGallery': 'Gallery',
      'photoRemove': 'Remove photo',
      'photoNotice':
          'Dhruv, your astrologer, will look at your photo to answer. It is not saved.',
      'photoFailed': 'Could not add that photo. Please try another.',
      'photoSent': 'Photo',
      'openCompatibility': 'Open Compatibility',
      'pressBackAgain': 'Press back again to exit',
      'rateApp': 'Rate AstroDaily',
      'updateReadyRestart': 'Update ready — Restart',
      'updateRequiredTitle': 'Update AstroDaily',
      'updateRequiredBody': 'Get the new version to keep using the app.',
      'updateRequiredButton': 'Update',
      'askLeft': '{n} questions left today',
      'askLeftFree': '{n} free questions left today',
      'askAbout': 'Ask about this',
      'askAboutChip': 'About: {label}',
      'askTry': 'Try asking',
      'askSt_planet1': 'Why is this showing up for me now?',
      'askSt_planet2': 'How can I make the best of it today?',
      'askSt_planet3': 'What does this planet mean in my chart?',
      'askSt_today1': 'Why is today scored like this?',
      'askSt_today2': 'What should I go easy on today?',
      'askSt_today3': 'When is a good time for an important talk?',
      'askSt_week1': 'Which day is best for something important?',
      'askSt_week2': 'Why is my slowest day slow?',
      'askSt_week3': 'How should I plan my week?',
      'askSt_worship1': 'Why this deity on this day?',
      'askSt_worship2': 'What does the mantra mean?',
      'askSt_worship3': 'Can I do this without a full ritual?',
      'askSt_chart1': 'Explain this in simple words',
      'askSt_chart2': 'What does this mean for me?',
      'askSt_period1': 'What does this life period mean for me?',
      'askSt_period2': 'What should I focus on in it?',
      'askSt_calendar1': 'What is special about this day?',
      'askSt_calendar2': 'Is it a good day to start something?',
      'askSt_datecheck1': 'Why is this date rated this way?',
      'askSt_datecheck2': 'What if I can only do it on this date?',
      'askSt_datecheck3': 'Which date would you suggest instead?',
      'fifteenTitle': 'The 15 muhurtas of the day',
      'muhurtaOf': '{n} of 15 · day',
      'natureGood': 'Good',
      'natureNeutral': 'Fair',
      'natureBad': 'Avoid',
      'monthView': 'Month',
      'bestForTitle': 'Best time for this',
      'choghadiyaDay': 'Choghadiya through the day',
      'slotsDay': 'Day',
      'slotsNight': 'Night',
      'specialTimes': 'Special times',
      'sunriseSunset': 'Sunrise {a} · Sunset {b}',
      'hourByHour': 'Your day, hour by hour',
      'showTonight': 'Show tonight',
      'slotNow': 'NOW',
      'slotVeryGood': 'Very good time',
      'slotGood': 'Good time',
      'slotSmallThings': 'Okay for small things',
      'slotGoEasy': 'Go easy',
      'slotNoNewStarts': 'No new starts',
      'slotGoodFor': 'Good for',
      'slotAvoid': 'Better to avoid',
      'slotTraditionalTitle': 'Traditional name',
      'askAboutThisTime': 'Ask Dhruv about this time',
      'smallThingsTime': 'Time for small things',
      'fullPanchang': 'Full panchang details',
      'panchangTitle': 'Panchang details',
      'slotForNoNew': 'Everyday work, and things already going on.',
      'slotNotNoNew': 'New work, signing papers or setting off on a journey.',
      'slotForEasy': 'Carry on with what you have already started.',
      'slotNotEasy': 'Starting something new and important.',
      'slotForAmrit': 'Almost any important work.',
      'slotForShubh': 'Puja, family events and new beginnings.',
      'slotForLabh': 'Business, buying and selling, and money matters.',
      'slotForChar': 'Travel, errands and everyday work.',
      'slotForFair': 'Everyday work.',
      'slotForGood': 'Starting something important.',
      'slotChoghadiya': '{name} choghadiya',
      'andWord': 'and',
      'muhurtaNoWindow': 'No good time today for this task.',
      'muhurtaNoSunrise':
          'There is no sunrise here on this day, so there are no good times to show.',
      'muhurta': 'Muhurta',
      'muhurtaIntro': 'Pick a task to see the best days and times for it.',
      'taskTravel': 'Journey',
      'taskBusiness': 'Job or business',
      'taskVehicle': 'Vehicle',
      'taskHousewarming': 'Housewarming',
      'taskProperty': 'Property',
      'dcCardTitle': 'Is a date good for it?',
      'dcCardSub':
          'Check a day for a journey, marriage, an event, a job and more',
      'dcTitle': 'Pick a date',
      'calOpenDay': 'Open this day',
      'calSeeDay': 'See this day',
      'calTools': 'TOOLS',
      'dcShort': 'Date check',
      'calUnlockDay': 'Unlock this day',
      'calUnlockTitle': 'See every day of the month',
      'calUnlockLine': 'Scores for all days: Premium',
      'calUnlockScores': 'Unlock every day’s score',
      'calTodayPrefix': 'Today',
      'calFastsTool': 'Fasts and reminders',
      'dcPlanning': 'What are you planning?',
      'dcWhich': 'Which date?',
      'taskMarriage': 'Marriage',
      'taskCelebration': 'Celebration or event',
      'taskJob': 'Interview or new job',
      'taskStudy': 'Starting a course',
      'dcBest': 'A very good day for this.',
      'dcGood': 'A good day for this.',
      'dcOkay': 'An average day. It can work, with some care.',
      'dcAvoid': 'Better avoided. Another date would suit more.',
      'dcFullTitle': 'See the full answer',
      'dcFullLine': 'Best times, every reason and better days nearby: Premium',
      'dcTaskLocked': 'This activity is part of Premium.',
      'dcTimes': 'Best times that day',
      'dcWhy': 'Why',
      'dcBetter': 'Better days nearby',
      'dcNote': 'A tendency from Panchang rules, not a guarantee.',
      'dcTara': 'Your birth star was checked too.',
      'rateBest': 'Best',
      'rateGood': 'Good',
      'rateOkay': 'Okay',
      'rateAvoid': 'Avoid',
      'muhurtaLocked': 'Muhurta is part of Premium.',
      'muhurtaWhere': 'Where will it happen?',
      'useHomeCity': 'Use my home city',
      'directionOfTravel': 'Direction of travel',
      'sounds': 'Sounds',
      'sceneSleep': 'Sleep',
      'sceneSleepLine': 'Drift into deep rest.',
      'sceneFocus': 'Focus',
      'sceneFocusLine': 'A steady mind for the work in front of you.',
      'sceneCalm': 'Calm',
      'sceneCalmLine': 'Let the day soften and settle.',
      'whiteNoise': 'White noise',
      'pinkNoise': 'Pink noise',
      'breatheIn': 'Breathe in',
      'breatheOut': 'Breathe out',
      'timerOff': 'Off',
      'minutesShort': '{n} min',
      'dirEast': 'East',
      'dirSouth': 'South',
      'dirWest': 'West',
      'dirNorth': 'North',
      'muhurtaMore': 'Show more days',
      'muhurtaNone': 'No days to show.',
      'premium': 'AstroDaily Premium',
      'premiumSubtitle': 'Your whole day, unlocked',
      'unlockAll': 'Unlock all features',
      'featHoroscope': 'Horoscope',
      'featPlanets': 'Planets',
      'featCalendar': 'Calendar',
      'featMuhurta': 'Muhurta',
      'featShubh': 'Shubh time',
      'featAsk': 'Ask',
      'unitMonth': 'month',
      'unitYear': 'year',
      'closeIt': 'Close',
      'payTitle': 'Plan your days\nwith the stars',
      'paySub': 'Every good time, every area, every day. Ask Dhruv anything.',
      'payChoose': 'CHOOSE YOUR PLAN',
      'payWhat': 'WHAT YOU GET',
      'payPeek': 'A PEEK INSIDE',
      'planFree': 'Free',
      'planForever': 'forever',
      'planPerMonth': 'per month',
      'planPerYear': 'per year',
      'planBest': 'BEST VALUE',
      'planApprox': '{price} a month',
      'pricesUnavailable': 'Could not load prices',
      'colFree': 'FREE',
      'colPremium': 'PREMIUM',
      'rowAreas': 'Career & Money',
      'rowAreasMore': 'Love, Health, Mind',
      'rowTimes': 'Best times & times to avoid',
      'rowHoroscope': 'Full daily horoscope',
      'rowReminders': 'Reminders for good times',
      'rowAsk': 'Questions with Dhruv',
      'rowCalendar': 'Calendar days ahead',
      'rowPlanets': 'Planet stories',
      'rowMore': 'Date check & all Sounds',
      'valTeaser': 'teaser',
      'valLimit': '3 free a day',
      'valFirstDay': '3 first day, then 1 a day',
      'valMore': '30 a day',
      'valSome': 'some',
      'valAll': 'all',
      'peekTimes': 'Best time today',
      'peekTimesBody': 'Know when to start, sign or travel.',
      'peekSky': 'Sky ahead',
      'peekSkyBody': 'Full Moon reminders before they arrive.',
      'continueWith': 'Continue with {plan} · {price}',
      'startFreeTrial': 'Start free trial',
      'trialPriceOne': '1 day free, then {price}',
      'trialPrice': '{days} days free, then {price}',
      'planMonthly': 'Monthly',
      'planYearly': 'Yearly',
      'saveYearly': 'Save {n}%',
      'renewNote': 'Renews automatically. Cancel anytime in Google Play.',
      'subsUnavailable': 'Subscriptions are not available yet.',
      'youArePremium': 'You have Premium',
      'premiumRenews': 'Renews on {d}',
      'premiumEnds': 'Ends on {d}',
      'premiumTrialEnds': 'Free trial, ends on {d}',
      'testStoreTitle': 'Test store',
      'testStoreBody':
          'Buy {plan} for {p}? This is a test: no money is charged.',
      'testCancel': 'Stop renewal (test)',
      'testEnd': 'End now (test)',
      'buy': 'Buy',
      'notNow': 'Not now',
      'unlockPremium': 'Unlock with Premium',
      'readFull': 'Read the full horoscope with Premium',
      'lockedDay': 'Days after tomorrow are part of Premium.',
      'seePremium': 'See Premium',
      'purchaseFailed':
          'The purchase could not be completed. Please try again.',
      'paymentRefused':
          "The payment didn't go through. Try again with another UPI app, like Paytm or PhonePe.",
      'premiumActive': 'Premium is now active.',
      'skyTitle': 'Sky',
      'skyAhead': 'The sky ahead',
      'skyRange': "Next 60 days · times in your phone's clock",
      'skyAll': 'All',
      'skyRetro': 'Retrogrades',
      'skySigns': 'Sign changes',
      'skyMoon': 'Moon phases',
      'skyThisWeek': 'This week',
      'skyKindIngress': 'Sign change',
      'skyKindRetrograde': 'Turns retrograde',
      'skyKindDirect': 'Turns direct',
      'skyKindNew': 'New Moon',
      'skyKindFull': 'Full Moon',
      'skyForYou': 'What it means for you',
      'skyHouse': 'House {n}',
      'skyDays': 'in {n} days',
      'skyNone': 'Nothing coming up here.',
      'skyNeedProfile':
          'Add your birth details to see what each event means for you.',
      'skyLoadError':
          'Could not load the sky. Check your connection and try again.',
      'skyFromMoon': 'Counted from your Moon sign',
      'solarTitle': 'Solar system',
      'solarHomeTitle': 'The planets, live in 3D',
      'solarHomeSubtitle': 'Spin the solar system and see where each one is today',
      'solarSubtitle': 'See the planets in 3D',
      'solarLoadFailed':
          'The solar system view could not start. Please try again.',
      'solarCityTitle': 'Choose a city for your sky',
      'solarCityFailed': 'That city has no coordinates for the sky view. Pick another city.',
      'accountDeleted': 'Your account was deleted.',
      'freePlan': 'Free plan',
      'seeWhatPremiumAdds': 'See what Premium adds',
      'askSug1': 'How is my day today?',
      'askSug2': 'What are my good times today?',
      'askSug3': 'What does my chart say about love?',
      'askSug4': 'What does my current dasha mean?',
      'notSet': 'Not set',
      'yourDay': 'Your day',
      'exploreTitle': 'Coming up for you',
      'exploreFastFallbackTitle': 'Next fast',
      'exploreFastFallbackSub': 'Ekadashi & fasts',
      'exploreWeekTitle': 'Week ahead',
      'exploreWeekSub': 'Your next 7 days',
      'exploreMuhurtaTitle': 'Good timings',
      'exploreMuhurtaSub': 'Puja, travel, buying',
      'exploreDateCheckTitle': 'Check a date',
      'exploreDateCheckSub': 'Is your date good?',
      'exploreMatchTitle': 'Love match',
      'exploreMatchSub': 'Compare two charts',
      'exploreYogasTitle': 'Your yogas',
      'exploreYogasSub': 'What your chart holds',
      'showMe': 'Show me',
      'bubblePremiumNote': 'Includes Premium features',
      'bubbleOnDate': '{name} is on {date}.',
      'bubbleFastSoonSub': 'Want to see when to break the fast?',
      'bubbleFestivalSub': 'See what the panchang says for this day.',
      'bubbleDashaTitle': '{planet} period has started.',
      'bubbleDashaSub': 'See what this chapter highlights in your chart.',
      'bubbleSolarTitle': 'See where the planets sit today.',
      'bubbleSolarSub': 'Spin the 3D solar system view.',
      'bubbleMatchTitle': 'Curious how two charts compare?',
      'bubbleMatchSub': 'Check a 36-point guna match together.',
      'bubbleWeekTitle': 'See your next seven days.',
      'bubbleWeekSub': 'Spot the steadier and slower days ahead.',
      'bubbleMuhurtaTitle': 'Looking for good times?',
      'bubbleMuhurtaSub': 'Check choghadiya for puja, travel or buying.',
      'bubbleDateCheckTitle': 'Planning something important?',
      'bubbleDateCheckSub': 'Check how a future date suits your plan.',
      'bubbleYogasTitle': 'See the yogas in your chart.',
      'bubbleYogasSub': 'Combinations active in your kundli.',
      'bubbleDashaGenericTitle': 'Explore your life periods.',
      'bubbleDashaGenericSub': 'See the dasha cycle shaping right now.',
      'bubbleSkyTitle': 'See what moves in the sky next.',
      'bubbleSkySub': 'Full moons, sign shifts and retrogrades ahead.',
      'bubbleWorshipTitle': 'Take a quiet moment for japa.',
      'bubbleWorshipSub': "Today's weekday mantra and 108 counter.",
      'bubbleSoundsTitle': 'Listen to calm chants and sounds.',
      'bubbleSoundsSub': 'Mantras, ambient focus and sleep scenes.',
      'bubbleVoiceTitle': 'Talk to Dhruv out loud.',
      'bubbleVoiceSub': 'Tap the mic in chat to ask by voice.',
      'bubblePhotoTitle': 'Share a photo with Dhruv.',
      'bubblePhotoSub': 'Upload a palm or chart image in chat.',
      'notifMatchTitle': 'Compare two birth charts',
      'notifMatchBody': 'See a 36-point guna match with someone important to you.',
      'notifMuhurtaTitle': 'Find good timings today',
      'notifMuhurtaBody': 'Check good windows for puja, travel, or new starts.',
      'notifDateCheckTitle': 'Planning a big date?',
      'notifDateCheckBody': 'Check how an upcoming date lines up for your task.',
      'notifYogasTitle': 'See your chart yogas',
      'notifYogasBody': 'Discover the planetary combinations in your birth chart.',
      'notifSolarTitle': 'Planets in 3D today',
      'notifSolarBody': 'Spin the solar system to see where each planet sits today.',
      'matchThem': 'Them',
      'matchHeroTitle': 'How well do you two match?',
      'matchHeroSubtitle': 'A 36-point Vedic guna match from both birth charts',
      'matchWhatChecked': 'What gets checked',
      'matchPointsLabel': 'points',
      'matchNeedDetailsLine': 'You need their birth date, time and place',
      'matchAddDetails': 'Add their birth details',
      'kootaGana': 'Gana',
      'kootaGanaDesc': 'Temperament',
      'kootaBhakoot': 'Bhakoot',
      'kootaBhakootDesc': 'Emotional bond',
      'kootaNadi': 'Nadi',
      'kootaNadiDesc': 'Health, energy',
      'kootaMaitri': 'Graha Maitri',
      'kootaMaitriDesc': 'Friendship of minds',
      'kootaYoni': 'Yoni',
      'kootaYoniDesc': 'Closeness',
      'kootaTara': 'Tara',
      'kootaTaraDesc': 'Birth stars',
      'kootaVashya': 'Vashya',
      'kootaVashyaDesc': 'Pull on each other',
      'kootaVarna': 'Varna',
      'kootaVarnaDesc': 'Outlook',
      'addPersonLead': 'Add their details to see your match',
      'addPersonReady': 'Ready. See how you and {name} match.',
      'personTheirName': 'Their name',
      'personNameHint': 'Type a name',
      'pickCityHint': 'Choose city',
      'timeBirthHint': 'Ask them, or check their birth certificate.',
      'savedPrivately': 'Saved privately to your account',
      'seeOurMatch': 'See our match',
      'decTitle': 'What’s on your mind?',
      'decSub': 'Pick the one closest to you.',
      'decLove': 'Love & marriage',
      'decLoveLine': 'Together or single',
      'decJob': 'Job or business',
      'decJobLine': 'A step or a change',
      'decMoney': 'Money',
      'decMoneyLine': 'Buying, saving, debt',
      'decFamily': 'Family',
      'decFamilyLine': 'Parents, kids, home',
      'decStudies': 'Studies',
      'decStudiesLine': 'Exams and results',
      'decOther': 'Something else',
      'decOtherLine': 'Write it yourself',
      'decDate': 'A date',
      'decDateLink': 'Have a date in mind?',
      'decOtherTitle': 'Tell Dhruv in your own words',
      'decOtherHint': 'For example: Will I get to go abroad?',
      'decOtherNote': 'Write it in Hindi or English.',
      'decOtherIdeas': 'Not sure what to write?',
      'decIdeaAbroad': 'Going abroad',
      'decIdeaHome': 'Buying a home',
      'decIdeaChart': 'Just curious about my chart',
      'decAsk': 'Ask Dhruv',
      'decChange': 'Change',
      'decYes': 'Yes, that’s it',
      'decRewrite': 'Let me change it',
      'decUnreached': 'Could not reach Dhruv. Please try again.',
      'decLoveTitle': 'Which is closest?',
      'decSomeone': 'I have someone in mind',
      'decSomeoneLine': 'Next: add their birth details',
      'decSingle': 'I’m waiting to meet someone',
      'decSingleLine': 'No other details needed',
      'decTrouble': 'We’re having problems',
      'decTroubleLine': 'Talk it through with Dhruv',
      'decGetAnswer': 'Get my answer',
      'decFailed': 'Could not get your answer. Please try again.',
      'decWhen': 'When',
      'decSeeDates': 'See my dates',
      'decNoDates': 'No good day in the coming months.',
      'decYourAnswer': 'Your answer',
      'hardHeadMarriage': 'See when to get married',
      'hardHeadJob': 'See when to take the job',
      'hardHeadMoney': 'See when to make your move',
      'hardHeadSingle': 'See your good days to meet people',
      'hardHeadTrouble': 'See your good days together',
      'hardHeadFamily': 'See your good days for home',
      'hardHeadStudies': 'See when to begin',
      'hardHeadDate': 'See your best dates and times',
      'hardSub': 'Your best dates, and ask Dhruv anything',
      'hardFree': '{days} days free',
      'hardFreeOne': '1 day free',
      'hardThen': 'then {price} per month',
      'hardPerMonth': '{price} per month',
      'hardSubscribe': 'Subscribe',
      'hardRenews': 'Renews monthly. Cancel anytime in Google Play.',
      'hardPaidTrial': '{days} days for {cost}',
      'hardPaidTrialOne': '1 day for {cost}',
      'startPaidTrial': 'Start {cost} trial',
      'thenPrice': 'then {price}',
      'paidTrialRenews': 'Trial. First auto-pay on {d}',
      'upiReceiver': 'Your UPI app will show {name}, the maker of AstroDaily.',
      'autopayNote': 'Renews by auto-pay.',
      'cancelAutopay': 'Cancel auto-pay',
      'cancelAutopayTitle': 'Cancel auto-pay?',
      'cancelAutopayBody': 'You will not be charged again. Premium stays until the period you paid for ends.',
      'keepAutopay': 'Keep it',
      'cancelAutopayDone': 'Auto-pay cancelled',
      'cancelAutopayFailed': 'Could not cancel. Try again.',
      'videoMute': 'Turn sound off',
      'videoUnmute': 'Turn sound on',
    },
    'hi': {
      'today': 'आज',
      'homeWidget': 'होम-स्क्रीन विजेट',
      'addWidget': 'जोड़ें',
      'widgetSheetTitle': 'आपका दिन, आपकी होम स्क्रीन पर',
      'widgetSheetLine': 'ऐप खोले बिना देखें।',
      'widgetSheetAdd': 'होम स्क्रीन पर जोड़ें',
      'widgetDayName': 'आपका दिन',
      'widgetPlanetsName': 'ग्रह',
      'widgetColourName': 'रंग और बाकी',
      'widgetSkip': 'आज न खाएँ',
      'widgetTravel': 'यात्रा',
      'widgetHair': 'बाल और नाखून',
      'forToday': 'आज के लिए',
      'widgetManual':
          'होम स्क्रीन पर किसी खाली जगह को दबाकर रखें, विजेट चुनें, फिर AstroDaily।',
      'widgetAdded': 'होम स्क्रीन पर जुड़ गया',
      'widgetNotSeen':
          'होम स्क्रीन पर नहीं दिख रहा? वहाँ किसी खाली जगह को दबाकर रखें, विजेट चुनें, फिर AstroDaily, और उसे खींचकर रख दें।',
      'widgetSettingsLine':
          'कुछ फ़ोन में ऐप की सेटिंग में "होम स्क्रीन शॉर्टकट" की अनुमति देनी होती है।',
      'widgetOpenSettings': 'ऐप की सेटिंग खोलें',
      'calendar': 'कैलेंडर',
      'worshipToday': 'आज की उपासना',
      'didYouKnow': 'क्या आप जानते हैं?',
      'worshipSub': 'आज का मंत्र और जप',
      'japa': 'जप',
      'japaTap': 'हर जप पर टैप करें',
      'japaDone': '108 पूरे',
      'japaReset': 'फिर से शुरू करें',
      'colourOfDay': 'आज का रंग',
      'offeringOfDay': 'पारंपरिक चढ़ावा',
      'worshipNote':
          'परंपराएँ परिवार और क्षेत्र के अनुसार अलग हो सकती हैं। यह चिंतन और भक्ति के लिए है, सलाह नहीं।',
      'worshipReminder': 'उपासना याद दिलाना',
      'worshipReminderNote':
          'सुबह वार के हिसाब से संदेश, जैसे "मंगलवार हनुमान जी का दिन है"।',
      'notifications': 'सूचनाएँ',
      'inboxEmpty':
          'अभी कुछ नहीं। हमारे भेजे संदेश यहाँ दिखेंगे, ताकि छूटा हुआ संदेश आप पढ़ सकें।',
      'yesterday': 'कल',
      'open': 'खोलें',
      'weekAhead': 'आपका आने वाला हफ़्ता',
      'weekTopic': 'आने वाला हफ़्ता',
      'weekRest': 'आपका सबसे अच्छा दिन कौन-सा है?',
      'weekUnlock': 'पूरा हफ़्ता देखें',
      'weekFullDay': 'पूरे दिन की जानकारी देखें',
      'weekScoreScale': '5 में से स्कोर',
      'weekBestDay': 'सबसे अच्छा दिन',
      'weekBestTip': 'ज़रूरी काम की योजना बनाएँ',
      'weekEasyTip': 'कम काम रखें',
      'weekTodayInFull': 'आज की पूरी जानकारी देखें',
      'weekTomorrowInFull': 'कल की पूरी जानकारी देखें',
      'weekGoodPlan': 'कोई ज़रूरी काम पूरा करने के लिए समय निकालें।',
      'weekEasyPlan': 'शुरू किए हुए काम समेटें और नई योजनाएँ बाद के लिए रखें।',
      'weekSteadyPlan': 'अपनी रोज़ की योजना पर चलें और एक बार में एक काम करें।',
      'weekScoreDenominator': '5 में से',
      'weekSpecialCaption': '{date} को {events}',
      'weekScore': '5 में से {n}',
      'weekLockedDay': 'आपकी कुंडली के हिसाब से {n} और दिन का स्कोर है',
      'weekLockedDays': 'आपकी कुंडली के हिसाब से {n} और दिनों के स्कोर हैं',
      'worshipTopic': '{day} पूजा: {deity}',
      'worshipTopicNote': 'मंत्र {m}। {meaning}',
      'muhurtaTopic': 'मुहूर्त: {task}, {date}',
      'goodDay': 'अच्छा दिन',
      'easyDay': 'सँभलकर चलने का दिन',
      'steadyDay': 'सामान्य दिन',
      'fullMoon': 'पूर्णिमा',
      'newMoon': 'अमावस्या',
      'festivals': 'त्योहार',
      'fastsTitle': 'व्रत और रिमाइंडर',
      'fastsCardSub': 'एक शाम पहले की सूचना और अपने शहर का समय देखें',
      'fastsPickLine': 'जो व्रत आप रखते हैं उन्हें चुनें। हम एक शाम पहले याद दिलाएँगे।',
      'fastsReminderNote': 'एक शाम पहले के रिमाइंडर “मैं” में सुझाव और याद दिलाना सेटिंग के अनुसार चलते हैं।',
      'fastsUpcoming': 'आने वाले व्रत',
      'fastsEmpty': 'अगले 60 दिनों में कोई चुना हुआ व्रत नहीं है।',
      'fastsParana': 'पारण',
      'fastsAfterSunrise': '{time} के बाद (द्वादशी पहले समाप्त)',
      'fastsMoonrise': 'चंद्रोदय',
      'fastsPradoshKaal': 'प्रदोष काल',
      'fastsTraditionNote': 'तिथियाँ आपके शहर के लिए स्मार्त नियमों पर आधारित हैं। परंपरा और स्थानीय पंचांग के अनुसार समय बदल सकता है।',
      'fastsKeptLabel': 'मेरे व्रत',
      'fastsNoneKept': 'कोई नहीं चुना गया',
      'quickReplyNotification': 'तुरंत जवाब वाली सूचना',
      'quickReplyNotificationNote': 'ध्रुव से कभी भी पूछने के लिए सूचना पट्टी में एक बॉक्स रखें।',
      'dailyReminder': 'रोज़ की याद',
      'dailyReminderNote':
          'हर सुबह देखिए कि कोई ग्रह आपके दिन पर कैसे असर डालता है।',
      'reminderTime': 'याद का समय',
      'transitAlerts': 'ग्रह परिवर्तन अलर्ट',
      'transitAlertsNote':
          'जब कोई ग्रह राशि बदलता है या वक्री होता है, तब संदेश।',
      'extraTips': 'सुझाव और याद दिलाना',
      'extraTipsNote':
          'जन्मदिन, चंद्र दिन, रविवार को हफ़्ते की झलक और शाम को कल की झलक। दिन में एक से ज़्यादा नहीं।',
      'offers': 'ऑफ़र',
      'offersNote': 'प्रीमियम ऑफ़र की सूचनाएँ कभी-कभी पाएँ।',
      'notifyDenied':
          'अलर्ट पाने के लिए फ़ोन की सेटिंग में AstroDaily की सूचनाएँ चालू करें।',
      'special_ekadashi': 'एकादशी',
      'special_pradosh': 'प्रदोष',
      'special_sankashti': 'संकष्टी चतुर्थी',
      'special_purnima': 'पूर्णिमा',
      'shukla': 'शुक्ल पक्ष',
      'krishna': 'कृष्ण पक्ष',
      'tomorrow': 'कल',
      'horoscopeToday': 'आज का आपका राशिफल',
      'horoscopeTomorrow': 'कल का आपका राशिफल',
      'buildingToday': 'आज का आपका राशिफल बन रहा है',
      'buildingTomorrow': 'कल का आपका राशिफल बन रहा है',
      'chart': 'कुंडली',
      'ask': 'पूछें',
      'me': 'प्रोफ़ाइल',
      'outOf5': '5 में से',
      'suitsToday': 'आज उपयुक्त',
      'goEasyOn': 'थोड़ा संभलकर',
      'goodTime': 'शुभ समय',
      'goEasyTime': 'संभलकर',
      'askWhy': 'क्यों पूछें',
      'timingWhy': 'क्यों?',
      'forYou': 'आपके लिए',
      'forYouGoodTitle': 'आज का दिन आपके लिए अच्छा क्यों है',
      'forYouNormalTitle': 'आज का दिन सामान्य क्यों है',
      'forYouFinishTitle': 'आज पुराना काम पूरा करना बेहतर क्यों है',
      'forYouNames': 'पारंपरिक नाम: {names}',
      'askTheGuide': 'ध्रुव से पूछें',
      'whySuits': 'आज यह मेरे लिए ठीक क्यों है?',
      'whyEasy': 'आज इसमें ढील क्यों देनी चाहिए?',
      'signCaption': '{sign} · आपकी चंद्र राशि',
      'headline1': 'धीमा दिन। आराम से चलें।',
      'headline2': 'शांत दिन। रोज़ के काम करें।',
      'headline3': 'सामान्य दिन। धीरे-धीरे आगे बढ़ें।',
      'headline4': 'आज पहल करने का अच्छा दिन है।',
      'headline5': 'बहुत अच्छा दिन। आगे बढ़ें।',
      'areaShort_career': 'करियर',
      'areaShort_money': 'पैसा',
      'areaShort_relationships': 'प्यार',
      'areaShort_health': 'सेहत',
      'areaShort_mind': 'मन',
      'askAboutArea': '{area} के बारे में पूछें',
      'areaLocked': 'Premium से {area} खोलें',
      'bestTimeToday': 'आज का शुभ समय',
      'bestTimeTomorrow': 'कल का शुभ समय',
      'bestTimeThatDay': 'उस दिन का शुभ समय',
      'dayLockedTitle': 'आगे के दिनों की योजना बनाएँ',
      'dayLockedBody': 'प्रीमियम के साथ हर दिन का स्कोर, शुभ समय और क्या टालें, सब देखें।',
      'nextWindow': 'अगला',
      'opensIn': '{t} में शुरू',
      'openNow': 'अभी चल रहा है',
      'unitHour': 'घं',
      'unitMin': 'मि',
      'remindBefore': 'शुरू होने से पहले याद दिलाएँ',
      'reminderSetAt': '{t} पर याद दिलाएँगे ✓',
      'reminderNeedsAllow': 'याद के लिए फ़ोन की सेटिंग में सूचनाएँ चालू करें',
      'noMoreToday': 'आज अब कोई शुभ समय नहीं बचा',
      'seeAll': 'सब देखें',
      'allTimes': 'सारे समय',
      'windowDone': 'हो गया',
      'windowNow': 'अभी',
      'remindMe': 'याद दिलाएँ',
      'reminderSet': 'याद दिलाएँगे ✓',
      'askAnything': 'ध्रुव से पूछें…',
      'dcPickAnother': 'दूसरी तारीख चुनें',
      'chLockHouse': 'आपके जीवन में इसका क्या मतलब है, पढ़ें',
      'chLockAspects': 'देखें यह किसे प्रभावित करता है',
      'chMorePlanets': '{n} और ग्रह',
      'chMoreLine': 'पूरी व्याख्या: प्रीमियम',
      'chPremiumTitle': 'आपकी पूरी कुंडली व्याख्या',
      'chPremiumBody': 'हर भाव में हर ग्रह, चारों विभाजित कुंडलियाँ, सभी योग, हर दशा और परिवार की कुंडलियाँ।',
      'chYogasFree': '{n} मिले · 1 मुफ़्त पढ़ें',
      'chYogaLock': 'हर योग पढ़ें',
      'chHowTo': 'इस कुंडली को कैसे पढ़ें',
      'chDashaLock': 'हर उप-काल का फल देखें',
      'chTapPlanet': 'पढ़ने के लिए ग्रह पर टैप करें।',
      'showLess': 'कम दिखाएँ',
      'muLockedA': 'हर दिन आपके काम का सबसे अच्छा समय',
      'muPreviewTitle': 'आपका अगला शुभ दिन · मुफ़्त',
      'muPreviewTime': 'सबसे शुभ समय',
      'muPreviewTimeLocked': 'सबसे शुभ समय प्रीमियम में है',
      'muPreviewBest': 'एक “सर्वोत्तम” दिन आने वाला है',
      'muPreviewAhead': 'अगले 30 दिनों में',
      'muPreviewPremium': 'प्रीमियम में और भी',
      'muPreviewUnlock': 'सभी शुभ दिन देखें',
      'muPreviewEmpty': 'अगले 30 दिनों में इस काम के लिए कोई शुभ दिन नहीं मिला।',
      'muPreviewOneMore': '1 और शुभ दिन',
      'muPreviewMore': '{n} और शुभ दिन',
      'muAnyDirection': 'कोई भी दिशा',
      'muNextGoodTravel': 'यात्रा के लिए आपका अगला शुभ दिन',
      'muNextGoodBusiness': 'नौकरी या व्यापार के लिए आपका अगला शुभ दिन',
      'muNextGoodVehicle': 'वाहन के लिए आपका अगला शुभ दिन',
      'muNextGoodHousewarming': 'गृह प्रवेश के लिए आपका अगला शुभ दिन',
      'muNextGoodProperty': 'संपत्ति के लिए आपका अगला शुभ दिन',
      'muInMorning': 'सुबह',
      'muInAfternoon': 'दोपहर में',
      'muInEvening': 'शाम को',
      'muStillLocked': 'अभी लॉक है',
      'muBestMonthPrefix': 'इस महीने एक “',
      'muBestMonthWord': 'सर्वोत्तम',
      'muBestMonthSuffix': '” दिन',
      'muTimeForDate': '{d} का समय',
      'muLockedChoghadiyaRahu': 'चौघड़िया और राहु काल',
      'askChartHint': 'अपनी कुंडली के बारे में पूछें…',
      'askSoundsHint': 'कोई ध्वनि या मंत्र माँगें…',
      'askThisDate': 'इस तारीख के बारे में पूछें…',
      'askThisDay': 'इस दिन के बारे में पूछें…',
      'askSkyHint': 'आगे के आसमान के बारे में पूछें…',
      'askDhruvAboutThis': 'इसके बारे में ध्रुव से पूछें',
      'askMyWeek': 'मेरे हफ़्ते के बारे में पूछें…',
      'windowSoonTitle': '{label} 15 मिनट में शुरू',
      'skySoonTitle': 'आज: {title}',
      'timesLocked': 'सारे शुभ समय Premium में देखें',
      'panchang': 'पंचांग',
      'tithi': 'तिथि',
      'nakshatra': 'नक्षत्र',
      'yoga': 'योग',
      'chooseMoonSign': 'अपनी चंद्र राशि चुनें',
      'moonSignHelp':
          'आपकी चंद्र राशि आपके दैनिक मार्गदर्शन का आधार है। इसे कभी भी बदल सकते हैं।',
      'moonSign': 'चंद्र राशि',
      'language': 'भाषा',
      'retry': 'फिर कोशिश करें',
      'loadError': 'आज का दिन लोड नहीं हो सका। कनेक्शन जाँचकर फिर कोशिश करें।',
      'signInNeeded': 'आगे बढ़ने के लिए साइन इन करें',
      'comingSoon': 'जल्द आ रहा है',
      'chartSoon': 'जन्म विवरण जोड़ने के बाद आपकी कुंडली यहाँ दिखेगी।',
      'askSoon':
          'अपने दिन और कुंडली के बारे में ध्रुव से पूछें। पहले साइन इन करना होगा।',
      'about':
          'यह सिर्फ़ सोच-विचार के लिए है। इसे इलाज, कानून या पैसों की सलाह न समझें।',
      'englishWording': 'कुछ पंक्तियाँ अभी अंग्रेज़ी में दिखाई गई हैं।',
      'theme': 'रात्रि',
      'homeCity': 'अपना शहर',
      'chooseCity': 'आप अभी कहाँ रहते हैं?',
      'cityHelp': 'इससे सूर्योदय और सूर्यास्त की सही जानकारी मिलती है।',
      'searchCity': 'अपना शहर खोजें',
      'typeMore': 'कम से कम दो अक्षर लिखें।',
      'noCity': 'कोई शहर नहीं मिला। दूसरी वर्तनी या पास का बड़ा शहर आज़माएँ।',
      'noBirthCity': 'शहर नहीं मिला? सबसे नज़दीकी बड़ा शहर चुनें। नतीजा लगभग वही रहेगा।',
      'didYouMean': 'क्या आप यह ढूँढ रहे हैं?',
      'searchError': 'खोज नहीं हो सकी। कनेक्शन जाँचकर फिर कोशिश करें।',
      'useDefaultCity': 'नई दिल्ली ही रखें',
      'defaultCity': 'नई दिल्ली',
      'changeCity': 'शहर बदलें',
      'account': 'खाता',
      'preferences': 'पसंद',
      'support': 'सहायता',
      'helpDesk': 'हेल्प डेस्क',
      'helpNoMail': 'कोई ईमेल ऐप नहीं मिला। support@astrodaily.co.in पर लिखें।',
      'helpSubject': 'सहायता',
      'helpWriteAbove': '(कृपया अपना सवाल इस लाइन के ऊपर लिखें)',
      'helpName': 'नाम',
      'helpEmail': 'ईमेल',
      'helpDevice': 'डिवाइस',
      'helpUserId': 'यूज़र आईडी',
      'remindersChannel': 'रिमाइंडर',
      'remindersChannelDescription':
          'आपने जिन शुभ समय और आसमान की घटनाओं के लिए याद दिलाने को कहा है',
      'signInTitle': 'साइन इन',
      'signInBody':
          'निजी कुंडली, दैनिक संदेश और ध्रुव के जवाब पाने के लिए साइन इन करें। तब तक आपकी चंद्र राशि और शहर इसी फ़ोन में रहते हैं।',
      'continueGoogle': 'Google से जारी रखें',
      'continueLabel': 'आगे बढ़ें',
      'chartScheme': 'कुंडली चार्ट',
      'segCore': 'मुख्य',
      'segPlanets': 'ग्रह',
      'segDasha': 'दशा',
      'wheelMoon': 'चंद्र राशि',
      'wheelStar': 'जन्म नक्षत्र',
      'wheelSun': 'सूर्य राशि',
      'wheelElement': 'तत्व',
      'wheelLagna': 'लग्न',
      'elFire': 'अग्नि',
      'elEarth': 'पृथ्वी',
      'elAir': 'वायु',
      'elWater': 'जल',
      'tagSun': 'अहं, जीवन का उद्देश्य',
      'tagMoon': 'भावनात्मक ज़रूरतें',
      'tagLagna': 'व्यक्तित्व और रूप',
      'inSign': '{s} में {p}',
      'houseN': 'भाव {n}',
      'retro': 'वक्री',
      'ownSign': 'स्वराशि',
      'exalted': 'उच्च',
      'debilitated': 'नीच',
      'runningPeriod': 'चल रही दशा',
      'mahadasha': 'महादशा',
      'antardasha': 'अंतर्दशा',
      'pratyantar': 'प्रत्यंतर दशा',
      'untilDate': '{d} तक',
      'allPeriods': 'सभी महादशाएँ',
      'schemeNorthNote':
          'उत्तर भारतीय: भाव स्थिर रहते हैं और राशियाँ बदलती हैं। भाव 1, आपका लग्न, सबसे ऊपर का हीरा है।',
      'schemeSouthNote':
          'दक्षिण भारतीय: राशियाँ स्थिर रहती हैं और भाव बदलते हैं। आपका लग्न वह खाना है जिस पर ल लिखा है।',
      'planetLetters': 'ग्रहों के अक्षर',
      'guideTitle': 'अपनी कुंडली कैसे पढ़ें',
      'guideNorth1':
          'सबसे ऊपर का हीरा भाव 1 है। बाकी भाव उससे वामावर्त (उल्टी दिशा में) गिनें।',
      'guideSouth1':
          'जिस खाने पर ल लिखा है वह भाव 1 है। बाकी भाव उससे दक्षिणावर्त (घड़ी की दिशा में) गिनें।',
      'guideNorth2':
          'हर भाव का चमकीला अंक भाव है। छोटा धूसर अंक उसकी राशि है, 1 (मेष) से 12 (मीन) तक।',
      'guideSouth2':
          'खाने कभी नहीं हिलते: मीन ऊपर बाएँ है, फिर राशियाँ घड़ी की दिशा में चलती हैं। खाने का चमकीला अंक उसका भाव है।',
      'guide3': 'अक्षर उस भाव में बैठे ग्रह हैं। (R) का मतलब ग्रह वक्री है।',
      'guide4':
          'ग्रह अपने भाव और अपनी राशि के अनुसार फल देता है। हर ग्रह का अर्थ जानने के लिए कुंडली टैब की ग्रह सूची खोलें।',
      'guideH1': '1. अपना लग्न खोजें',
      'guideH2': '2. अंक पढ़ें',
      'guideH3': '3. ग्रह खोजें',
      'guideH4': '4. सब जोड़कर देखें',
      'chartRashi': 'जन्म कुंडली',
      'chartNavamsa': 'नवांश',
      'navamsaNote':
          'नवांश (D9) हर राशि को नौ भागों में बाँटता है। इसे विवाह, साझेदारी और हर ग्रह की भीतरी शक्ति के लिए देखा जाता है। इसे उसी तरह पढ़ें, पर इसका अपना लग्न होता है।',
      'chartMoon': 'चंद्र कुंडली',
      'chartSaptamsa': 'D7 संतान',
      'chartDashamsa': 'D10 करियर',
      'moonNote':
          'चंद्र कुंडली में ग्रह और राशियाँ वही रहती हैं, पर गिनती लग्न की जगह आपकी चंद्र राशि से होती है। यह दिखाती है कि भीतर से आपको चीज़ें कैसी लगती हैं।',
      'saptamsaNote':
          'D7 (सप्तांश) हर राशि को सात भागों में बाँटता है। इसे संतान और अपने बनाए परिवार के लिए देखा जाता है। इसे उसी तरह पढ़ें, पर इसका अपना लग्न होता है।',
      'dashamsaNote':
          'D10 (दशांश) हर राशि को दस भागों में बाँटता है। इसे करियर और समाज में स्थान के लिए देखा जाता है। इसे उसी तरह पढ़ें, पर इसका अपना लग्न होता है।',
      'loveCardTitle': 'अपना जीवनसाथी खोजें',
      'loveTag': 'आपकी कुंडली पर आधारित',
      'loveTitle': 'प्रेम और साझेदारी',
      'loveWriting': 'आपकी कुंडली पढ़ी जा रही है…',
      'loveFailed': 'अभी आपका पाठ नहीं लिखा जा सका।',
      'schemeNorthMoon':
          'उत्तर भारतीय: भाव स्थिर रहते हैं और राशियाँ बदलती हैं। भाव 1, आपकी चंद्र राशि, सबसे ऊपर का हीरा है।',
      'schemeSouthMoon':
          'दक्षिण भारतीय: राशियाँ स्थिर रहती हैं और भाव बदलते हैं। आपकी चंद्र राशि वह चमकीला खाना है, भाव 1।',
      'schemeNorthOwn':
          'उत्तर भारतीय: भाव स्थिर रहते हैं और राशियाँ बदलती हैं। भाव 1, इस कुंडली का अपना लग्न, सबसे ऊपर का हीरा है।',
      'schemeSouthOwn':
          'दक्षिण भारतीय: राशियाँ स्थिर रहती हैं और भाव बदलते हैं। इस कुंडली का अपना लग्न वह खाना है जिस पर ल लिखा है।',
      'guideNorthMoon1':
          'सबसे ऊपर का हीरा भाव 1 है, आपकी चंद्र राशि। बाकी भाव उससे वामावर्त (उल्टी दिशा में) गिनें।',
      'guideSouthMoon1':
          'चमकीला खाना भाव 1 है, आपकी चंद्र राशि। बाकी भाव उससे दक्षिणावर्त (घड़ी की दिशा में) गिनें।',
      'loveAscendant': '{s} लग्न',
      'love7th': '7वाँ भाव',
      'tileSign': 'राशि',
      'tileHouse': 'भाव',
      'loveNavamsa': 'नवांश लग्न',
      'loveIn7th': 'आपके 7वें भाव में',
      'loveReadingTitle': 'आपका पाठ',
      'loveCompat': 'कुंडली मिलान करें',
      'matchTitle': 'कुंडली मिलान',
      'matchPick': 'किसी को चुनें',
      'matchAdd': 'व्यक्ति जोड़ें',
      'matchNeedsTime': 'जन्म का समय चाहिए',
      'matchFailed': 'अभी मिलान नहीं निकाला जा सका।',
      'matchYou': 'आप',
      'matchPoints': '{m} में से {p}',
      'personTitle': 'व्यक्ति जोड़ें',
      'familyTitle': 'मेरा परिवार',
      'familyAdd': 'जोड़ें',
      'familyOwnFirst': 'पहले अपना जन्म विवरण जोड़ें। फिर अपने परिवार को जोड़ें।',
      'familyEmptyTitle': 'अभी कोई नहीं जोड़ा',
      'familyEmptyBody': 'अपने परिवार का जन्म विवरण एक जगह रखें, कुंडली और मिलान के लिए।',
      'familyNoTime': 'जन्म का समय नहीं जोड़ा',
      'familyNoCity': 'जन्म का शहर नहीं जोड़ा',
      'familyLoadFailed': 'आपका परिवार लोड नहीं हो सका। कनेक्शन जाँचकर फिर कोशिश करें।',
      'familyEdit': 'विवरण बदलें',
      'familyDelete': 'हटाएँ',
      'familyDeleteTitle': '{name} को हटाएँ?',
      'familyDeleteBody': 'उनका जन्म विवरण, कुंडली और मिलान के नतीजे हट जाएँगे। ध्रुव से आपकी चैट बनी रहेंगी।',
      'familyDeleted': '{name} को हटा दिया',
      'familyDeleteFailed': 'हटाया नहीं जा सका। फिर कोशिश करें।',
      'familyLimit': 'आप अपने समेत {n} लोग तक सहेज सकते हैं। नया जोड़ने के लिए किसी को हटाएँ।',
      'familyAddLead': 'उनका जन्म विवरण जोड़ें',
      'familyRelationAsk': 'वे आपके क्या लगते हैं?',
      'familyRelationChoose': 'चुनें',
      'familyRelationOptional': 'ज़रूरी नहीं',
      'familyRelationMissing': 'चुनें कि वे आपके क्या लगते हैं।',
      'familyNoTimeBox': 'जन्म का समय नहीं पता',
      'familyTimeNotKnown': 'पता नहीं',
      'familyNoTimeHint': 'उनकी चंद्र राशि जन्म तिथि से निकलेगी। पूरी कुंडली और मिलान के लिए समय चाहिए।',
      'familyPickPlaceAgain': 'जन्म का स्थान फिर से चुनें।',
      'whichMoonTheirTitle': '{name} की चंद्र राशि कौन सी है?',
      'whichMoonTheirSub': '{date} को चंद्रमा एक राशि से दूसरी राशि में गया था, और जन्म का समय न होने से हम नहीं बता सकते कि {name} का जन्म किस राशि में हुआ।',
      'nameFitsTheirs': 'उनके नाम “{s}” से मेल खाता है',
      'relationSpouse': 'पति/पत्नी',
      'relationMother': 'माँ',
      'relationFather': 'पिता',
      'relationSon': 'बेटा',
      'relationDaughter': 'बेटी',
      'relationBrother': 'भाई',
      'relationSister': 'बहन',
      'relationGrandparent': 'दादा-दादी/नाना-नानी',
      'relationFriend': 'दोस्त',
      'relationOther': 'अन्य',
      'personName': 'नाम',
      'personNameMissing': 'नाम लिखें।',
      'personNameMe': '"मैं" के अलावा कोई और नाम चुनें।',
      'planetsToday': 'आज आपके ग्रह',
      'planetsTomorrow': 'कल आपके ग्रह',
      'planetYour': 'आपका {p}',
      'planetPlaced': '{s} में · {h}',
      'planetsWriting': 'आपके ग्रह पढ़े जा रहे हैं…',
      'planetsFailed': 'अभी आपके ग्रह कार्ड नहीं लिखे जा सके।',
      'shareCard': 'यह कार्ड शेयर करें',
      'planetScore': '5 में से {n}',
      'dashaSubs': 'उप-दशाएँ',
      'yogasTitle': 'योग और दोष',
      'yogasNone': 'इस कुंडली में आम योग या दोषों में से कोई नहीं दिखता।',
      'yogasEmptyTitle': 'कोई प्रमुख योग या दोष नहीं',
      'yogasEmptyLine': 'हम जिन आम योगों और दोषों की जाँच करते हैं, वे इस कुंडली में नहीं दिखते। यह कोई बुरा संकेत नहीं है।',
      'yogasAskChart': 'इस कुंडली के बारे में ध्रुव से पूछें',
      'yogasSeeDasha': 'दशा अवधि देखें',
      'yogaKindYoga': 'योग',
      'yogaKindDosha': 'दोष',
      'yogaKindPhase': 'चरण',
      'strengthTitle': 'बल',
      'aspectsTitle': 'दृष्टि',
      'aspectsText': 'यह भाव {h} को देखता है, जहाँ ये स्थित हैं: {p}।',
      'aspectsNone': 'यह भाव {h} को देखता है, जहाँ कोई ग्रह नहीं है।',
      'readingsTitle': 'इस कुंडली में ग्रह',
      'chartLagnaRow': 'प्रथम भाव',
      'matchSwap': 'अदला-बदली',
      'matchSummaryTitle': 'शब्दों में',
      'matchSummaryWriting': 'सार लिखा जा रहा है…',
      'matchSummaryFailed': 'अभी सार नहीं लिखा जा सका।',
      'matchStrongest': 'सबसे अच्छा मेल',
      'matchTalkAbout': 'इन पर बात करें',
      'matchReadMore': 'और पढ़ें',
      'matchShareScore': 'हमारा स्कोर शेयर करें',
      'matchShareFailed': 'स्कोर कार्ड शेयर नहीं हो पाया। फिर से कोशिश करें।',
      'matchAskDhruv': 'ध्रुव से पूछें',
      'matchAskThis': 'इस बारे में ध्रुव से पूछें',
      'matchLooksAt': 'इसमें क्या देखा जाता है',
      'matchScoreMeaning': '{score} का मतलब',
      'matchTryTogether': 'साथ में यह आज़माएँ',
      'matchOutOf': '{max} में से',
      'northStyle': 'उत्तर',
      'southStyle': 'दक्षिण',
      'ascShort': 'ल',
      'lagnaWord': 'लग्न',
      'addBirthTime': 'अपना जन्म का समय जोड़ें',
      'chartNeedsTime': 'पूरी कुंडली के लिए जन्म का समय चाहिए',
      'chartNeedsTimeBody':
          'इसके बिना हम आपका लग्न, भाव या चल रही दशा नहीं बता सकते।',
      'yourMoonSign': 'आपकी चंद्र राशि',
      'unknownTime': 'मुझे अपने जन्म का समय नहीं पता',
      'phTime': 'घं : मि',
      'am': 'AM',
      'pm': 'PM',
      'phPlace': 'शहर या कस्बा खोजें',
      'placeHint': 'आपके लग्न और समय क्षेत्र के लिए।',
      'astroKnowTitle': 'आप कौन सा ज्योतिष मानते हैं?',
      'astroKnowSub': 'AstroDaily भारत के वैदिक ज्योतिष पर चलता है, जो आपकी चंद्र राशि पर आधारित है।',
      'astroVedic': 'वैदिक (भारतीय)',
      'astroVedicSub': 'चंद्र राशि से',
      'astroWestern': 'पश्चिमी',
      'astroWesternSub': 'सूर्य राशि से',
      'astroNotSure': 'पक्का नहीं पता',
      'astroNote': 'यहाँ आपकी राशि उस राशि से अलग हो सकती है जिसे आप जानते हैं। दोनों सामान्य हैं।',
      'unknownPlace': 'मुझे अपना जन्म स्थान नहीं पता',
      'unknownPlaceHint': 'शहर के बिना हम आपका लग्न और भाव नहीं दिखा सकते। शहर आप बाद में जोड़ सकते हैं।',
      'birthCountry': 'जन्म का देश',
      'chooseCountry': 'देश चुनें',
      'birthState': 'राज्य, अगर पता हो',
      'chooseState': 'राज्य चुनें',
      'stateUnknown': 'मुझे नहीं पता',
      'searchList': 'खोजें',
      'nothingFound': 'कुछ नहीं मिला।',
      'addBirthCity': 'अपना जन्म का शहर जोड़ें',
      'chartNeedsCity': 'पूरी कुंडली के लिए जन्म का शहर चाहिए',
      'chartNeedsCityBody':
          'शहर के बिना हम आपका लग्न, भाव या चल रही दशा नहीं बता सकते।',
      'chartNeedsBoth': 'पूरी कुंडली के लिए जन्म का समय और शहर चाहिए',
      'chartNeedsBothBody':
          'इनके बिना हम आपका लग्न, भाव या चल रही दशा नहीं बता सकते।',
      'matchNeedsCity': 'जन्म का शहर चाहिए',
      'unknownTimeHint':
          'हम आपकी जन्म तिथि और नाम से आपकी चंद्र राशि सुझाएँगे।',
      'errTime': 'सही समय लिखिए, जैसे 07 : 45।',
      'whichMoonTitle': 'आपकी चंद्र राशि कौन सी है?',
      'whichMoonSub':
          '{date} को चंद्रमा एक राशि से दूसरी राशि में गया था, और जन्म का समय न होने से हम नहीं बता सकते कि आप किसके अंतर्गत जन्मे।',
      'nameFits': 'आपके नाम “{s}” से मेल खाता है',
      'confirmSign': '{sign} पक्का करें',
      'launchTitle': 'बारह राशियाँ। एक आपकी।',
      'launchSub':
          'अपनी चंद्र राशि और जन्म कुंडली का रोज़ का कार्ड पाने के लिए साइन इन करें।',
      'legalLead': 'जारी रखकर आप हमारी ',
      'legalTerms': 'शर्तें और नियम',
      'legalAnd': ' और ',
      'legalPrivacy': 'गोपनीयता नीति',
      'legalTail': ' से सहमत होते हैं।',
      'metaNote':
          'अपने विज्ञापनों को मापने के लिए हम Meta को बताते हैं कि ऐप इंस्टॉल हुआ, खोला गया या ट्रायल शुरू हुआ, आपकी विज्ञापन आईडी के साथ। ',
      'pageLoadFailed': 'यह पेज नहीं खुल सका। इंटरनेट जाँचें।',
      'setupTitle': 'अपने बारे में थोड़ा बताइए',
      'setupSub':
          'आपकी जन्म तिथि से आपकी चंद्र राशि और आज का कार्ड तय होता है।',
      'firstName': 'पहला नाम',
      'lastName': 'उपनाम',
      'dob': 'जन्म तिथि',
      'gender': 'लिंग',
      'phFirst': 'आपका पहला नाम',
      'phLast': 'आपका उपनाम',
      'phDob': 'दिन / माह / वर्ष',
      'genderHint': 'वैकल्पिक। बताना न चाहें तो ठीक है।',
      'female': 'महिला',
      'male': 'पुरुष',
      'other': 'अन्य',
      'saving': 'सहेज रहे हैं',
      'tryAgain': 'फिर कोशिश करें',
      'errFirst': 'पहला नाम लिखिए।',
      'errLast': 'उपनाम लिखिए।',
      'errDobFuture': 'जन्म तिथि आज के बाद की नहीं हो सकती।',
      'errDobOld': 'सही जन्म तिथि लिखिए।',
      'errDobShort': 'पूरी तारीख दिन / माह / वर्ष में लिखिए।',
      'setupFailed': 'सहेजा नहीं जा सका। इंटरनेट जाँचकर फिर कोशिश करें।',
      'pickBirthDate': 'अपनी जन्म तिथि चुनिए',
      'signInFailed': 'साइन इन नहीं हो सका। कृपया फिर कोशिश करें।',
      'signInNetwork': 'कनेक्शन नहीं है। इंटरनेट जाँचकर फिर कोशिश करें।',
      'signOut': 'साइन आउट',
      'signOutTitle': 'साइन आउट करें?',
      'signOutBody': 'आप कभी भी फिर से साइन इन कर सकते हैं।',
      'deleteAccount': 'मेरा खाता हटाएँ',
      'deleteTitle': 'खाता हटाएँ?',
      'deleteBody':
          'इससे आपका खाता, जन्म विवरण, चैट और सेटिंग हमारे सर्वर से हमेशा के लिए हट जाएँगे। इसे वापस नहीं किया जा सकता। इससे Google Play की सदस्यता रद्द नहीं होती: पहले उसे Google Play में रद्द करें।',
      'deleteConfirm': 'सब कुछ हटाएँ',
      'cancel': 'रद्द करें',
      'deleteFailed': 'खाता नहीं हट सका। कृपया फिर कोशिश करें।',
      'consentTitle': 'शुरू करने से पहले',
      'consentIntro':
          'AstroDaily निजी जानकारी के साथ काम करता है। इसका मतलब यह है।',
      'consentPoint1':
          'हम आपका Google साइन-इन विवरण, जन्म विवरण और चैट संदेश रखते हैं ताकि ऐप आपके लिए काम कर सके।',
      'consentPoint2':
          'आपके चैट संदेश और आपकी कुंडली व दिन का संक्षिप्त सार, और मिलान पूछने पर आपके सेव किए लोगों की चंद्र राशि व मिलान स्कोर (नाम, ईमेल या जन्म तिथि नहीं), उत्तर लिखने के लिए Google Gemini द्वारा संसाधित होते हैं। चैट में फ़ोटो जोड़ने पर वह उस संदेश का जवाब देने के लिए Google Gemini को भेजी जाती है और सेव नहीं की जाती।',
      'consentPoint3':
          'आपका जन्म विवरण कोई और नहीं देखता। हम डेटा नहीं बेचते और ऐप में विज्ञापन नहीं दिखाते। साइन-इन और सहमति के बाद, हम अपने विज्ञापनों को मापने के लिए Meta (Facebook) को बताते हैं कि ऐप इंस्टॉल हुआ या खोला गया और मुफ़्त ट्रायल शुरू हुआ, आपके फ़ोन की विज्ञापन आईडी के साथ। साइन-आउट करने पर यह बंद हो जाता है।',
      'consentPoint4':
          'आप कभी भी "मैं" टैब से अपना खाता और उसका सारा डेटा हटा सकते हैं।',
      'understood': 'समझ गए',
      'dataUseInfo': 'हम आपका डेटा कैसे इस्तेमाल करते हैं',
      'birthTitle': 'आपका जन्म विवरण',
      'birthHelp':
          'आपकी कुंडली जन्म की तारीख़, सही समय और जगह से बनती है। समय पक्का न हो तो परिवार से पूछ लें।',
      'birthDate': 'जन्म तिथि',
      'birthTime': 'जन्म का समय',
      'birthPlace': 'जन्म स्थान',
      'pickDate': 'तारीख़ चुनें',
      'pickTime': 'समय चुनें',
      'pickPlace': 'जगह चुनें',
      'save': 'सहेजें',
      'addBirth': 'अपना जन्म विवरण जोड़ें',
      'addBirthBody': 'अपनी कुंडली पर आधारित निजी दैनिक कार्ड पाएँ।',
      'birthSaveFailed': 'सहेजा नहीं जा सका। विवरण जाँचकर फिर कोशिश करें।',
      'birthIncomplete': 'कृपया तारीख़, समय और जगह चुनें।',
      'personalCard': 'निजी',
      'yourBirth': 'जन्म',
      'chartSignIn':
          'अपनी कुंडली देखने के लिए साइन इन करें और जन्म विवरण जोड़ें।',
      'chartNext': 'आपकी कुंडली का दृश्य अगला काम है, जो हम बना रहे हैं।',
      'askSignIn':
          'अपने दिन और कुंडली के बारे में ध्रुव से पूछने के लिए साइन इन करें।',
      'askHint': 'अपने दिन या कुंडली के बारे में पूछें',
      'dhruv': 'ध्रुव',
      'dhruvSubtitle': 'AI ज्योतिषी',
      'dhruvEarlierChat': 'ध्रुव से बातचीत',
      'dhruvLater': 'थोड़ी देर बाद फिर बात करते हैं',
      'dhruvRate': 'मुझे थोड़ा समय दें और फिर कोशिश करें',
      'dhruvAfter': '{time} के बाद फिर बात करते हैं',
      'dhruvRepliesAfter': '{time} के बाद सवाल',
      'dhruvNextDay': 'कल {time}',
      'dhruvDatedTime': '{date} को {time}',
      'dhruvPremium': 'रोज़ और सवाल',
      'dhruvBirth': 'ध्रुव से बात शुरू करने के लिए अपना जन्म विवरण जोड़ें।',
      'dhruvReport': 'रिपोर्ट करें',
      'dhruvReportSubject': 'ध्रुव के जवाब की रिपोर्ट',
      'dhruvReportTitle': 'इस जवाब की रिपोर्ट करें',
      'dhruvReportSubtitle': 'बताएँ कि इस जवाब में क्या गलत है।',
      'dhruvReportInaccurate': 'गलत या भ्रामक',
      'dhruvReportOffensive': 'आपत्तिजनक या अनुचित',
      'dhruvReportHarmful': 'असुरक्षित या नुकसानदेह',
      'dhruvReportOther': 'अन्य',
      'dhruvReportNoteHint': 'अतिरिक्त जानकारी (वैकल्पिक)',
      'dhruvReportThanks': 'धन्यवाद। आपकी रिपोर्ट भेज दी गई है।',
      'dhruvReportFailed': 'रिपोर्ट नहीं भेजी जा सकी। कृपया फिर कोशिश करें।',
      'offerTitle': 'बाद में पूछूँ कि कैसा रहा?',
      'yes': 'हाँ',
      'no': 'नहीं',
      'offerDone': 'ठीक है, मैं पूछूँगा कि कैसा रहा।',
      'offerFull': 'मेरे पास पूछने के लिए पहले से 10 बातें हैं। एक हटाएँ, फिर “हाँ” दबाएँ।',
      'offerSeeList': 'मेरी सूची देखें',
      'offerFailed': 'सेव नहीं हो पाया। फिर कोशिश करें।',
      'followupsTitle': 'ध्रुव को बताई बातें',
      'followupsNote': 'ध्रुव इनके बारे में पूछ सकता है कि कैसा रहा। जो न चाहें, उसे हटा दें।',
      'followupsOffers': 'आपके जवाब का इंतज़ार है',
      'followupsKept': 'इनके लिए आपने हाँ कहा है',
      'followupsEmpty': 'अभी यहाँ कुछ नहीं है। जब आप ध्रुव को किसी ख़ास दिन के बारे में बताएँगे, तो वह बाद में पूछ सकता है कि कैसा रहा।',
      'followupsRemove': 'हटाएँ',
      'followupsRemoveTitle': 'इसे हटाना है?',
      'followupsRemoveBody': 'ध्रुव इसके बारे में नहीं पूछेगा।',
      'followupsRemoveFailed': 'हट नहीं पाया। फिर कोशिश करें।',
      'dhruvOften': 'ध्रुव ख़ुद कितनी बार बात शुरू करे',
      'dhruvOftenNote': 'उपासना और व्रत के रिमाइंडर की सेटिंग अलग है।',
      'dhruvOftenDaily': 'रोज़',
      'dhruvOftenImportant': 'सिर्फ़ ज़रूरी बातें',
      'dhruvOftenOff': 'बंद',
      'dhruvOftenFailed': 'सेव नहीं हो पाया, इसलिए पहले वाली सेटिंग ही चालू है। फिर कोशिश करें।',
      'voiceMic': 'बोलकर लिखें',
      'voiceMicStop': 'सुनना रोकें',
      'voiceListening': 'सुन रहा हूँ…',
      'voiceMicDenied':
          'बोलकर लिखने के लिए फ़ोन की सेटिंग में माइक्रोफ़ोन की अनुमति दें।',
      'voiceNoRecognizer':
          'इस फ़ोन पर बोलकर लिखने की सुविधा उपलब्ध नहीं है।',
      'voiceFailed': 'साफ़ सुनाई नहीं दिया। कृपया फिर कोशिश करें।',
      'voiceSpeak': 'सुनें',
      'voiceStop': 'पढ़ना रोकें',
      'voiceNoTts':
          'इस भाषा के लिए फ़ोन में आवाज़ उपलब्ध नहीं है।',
      'askClear': 'चैट साफ़ करें',
      'askClearTitle': 'यह चैट साफ़ करें?',
      'askClearBody': 'संदेश हटा दिए जाएँगे और अगली चैट नई शुरू होगी।',
      'askDisclaimer':
          'यह सिर्फ़ सोच-विचार के लिए है। इसे इलाज, कानून या पैसों की सलाह न समझें।',
      'askSend': 'भेजें',
      'askThinking': 'सोच रहा हूँ…',
      'askDown':
          'ध्रुव अभी उपलब्ध नहीं है। कृपया थोड़ी देर में फिर कोशिश करें।',
      'askFailed': 'यह नहीं जा सका। कृपया फिर कोशिश करें।',
      'photoAttach': 'फ़ोटो जोड़ें',
      'photoCamera': 'कैमरा',
      'photoGallery': 'गैलरी',
      'photoRemove': 'फ़ोटो हटाएँ',
      'photoNotice':
          'जवाब देने के लिए आपके ज्योतिषी ध्रुव आपकी फ़ोटो देखेंगे। यह सेव नहीं की जाती।',
      'photoFailed': 'वह फ़ोटो नहीं जोड़ी जा सकी। कृपया दूसरी आज़माएँ।',
      'photoSent': 'फ़ोटो',
      'openCompatibility': 'कुंडली मिलान खोलें',
      'pressBackAgain': 'बाहर निकलने के लिए दोबारा बैक दबाएँ',
      'rateApp': 'AstroDaily को रेट करें',
      'updateReadyRestart': 'अपडेट तैयार है — रीस्टार्ट करें',
      'updateRequiredTitle': 'AstroDaily अपडेट करें',
      'updateRequiredBody': 'ऐप आगे चलाने के लिए नया वर्शन डालें।',
      'updateRequiredButton': 'अपडेट करें',
      'askLeft': 'आज {n} सवाल और पूछ सकते हैं।',
      'askLeftFree': 'आज {n} मुफ़्त सवाल और पूछ सकते हैं।',
      'askAbout': 'इस बारे में पूछें',
      'askAboutChip': 'विषय: {label}',
      'askTry': 'ये पूछ सकते हैं',
      'askSt_planet1': 'यह अभी मेरे सामने क्यों आ रहा है?',
      'askSt_planet2': 'आज मैं इसका सबसे अच्छा उपयोग कैसे करूँ?',
      'askSt_planet3': 'मेरी कुंडली में इस ग्रह का क्या मतलब है?',
      'askSt_today1': 'आज का स्कोर ऐसा क्यों है?',
      'askSt_today2': 'आज किस बात में धीमे चलूँ?',
      'askSt_today3': 'ज़रूरी बात करने का अच्छा समय कब है?',
      'askSt_week1': 'कोई ज़रूरी काम किस दिन करना ठीक रहेगा?',
      'askSt_week2': 'मेरा सबसे धीमा दिन धीमा क्यों है?',
      'askSt_week3': 'अपना हफ़्ता कैसे बाँटूँ?',
      'askSt_worship1': 'इस दिन यही देवता क्यों?',
      'askSt_worship2': 'इस मंत्र का क्या अर्थ है?',
      'askSt_worship3': 'क्या मैं इसे पूरे विधि-विधान के बिना कर सकता हूँ?',
      'askSt_chart1': 'इसे आसान शब्दों में समझाइए',
      'askSt_chart2': 'इसका मेरे लिए क्या मतलब है?',
      'askSt_period1': 'यह जीवन-काल मेरे लिए क्या मायने रखता है?',
      'askSt_period2': 'इसमें मुझे किस पर ध्यान देना चाहिए?',
      'askSt_calendar1': 'इस दिन में क्या खास है?',
      'askSt_calendar2': 'क्या आज कुछ नया शुरू करना ठीक है?',
      'askSt_datecheck1': 'इस तारीख की रेटिंग ऐसी क्यों है?',
      'askSt_datecheck2': 'अगर मैं इसे केवल इसी तारीख पर कर सकूँ तो?',
      'askSt_datecheck3': 'आप कौन सी तारीख सुझाएँगे?',
      'fifteenTitle': 'दिन के 15 मुहूर्त',
      'muhurtaOf': '15 में से {n} · दिन',
      'natureGood': 'शुभ',
      'natureNeutral': 'सामान्य',
      'natureBad': 'अशुभ',
      'monthView': 'माह',
      'bestForTitle': 'इसके लिए सबसे अच्छा समय',
      'choghadiyaDay': 'दिन भर का चौघड़िया',
      'slotsDay': 'दिन',
      'slotsNight': 'रात',
      'specialTimes': 'विशेष समय',
      'sunriseSunset': 'सूर्योदय {a} · सूर्यास्त {b}',
      'hourByHour': 'आपका दिन, घंटे के हिसाब से',
      'showTonight': 'रात का समय देखें',
      'slotNow': 'अभी',
      'slotVeryGood': 'बहुत अच्छा समय',
      'slotGood': 'अच्छा समय',
      'slotSmallThings': 'छोटे कामों के लिए ठीक',
      'slotGoEasy': 'थोड़ा संभलकर',
      'slotNoNewStarts': 'नया काम शुरू न करें',
      'slotGoodFor': 'किसके लिए अच्छा',
      'slotAvoid': 'इनसे बचना बेहतर',
      'slotTraditionalTitle': 'पारंपरिक नाम',
      'askAboutThisTime': 'इस समय के बारे में ध्रुव से पूछें',
      'smallThingsTime': 'छोटे कामों का समय',
      'fullPanchang': 'पूरा पंचांग देखें',
      'panchangTitle': 'पंचांग की जानकारी',
      'slotForNoNew': 'रोज़ के काम और जो काम पहले से चल रहे हैं।',
      'slotNotNoNew': 'नया काम, काग़ज़ों पर दस्तख़त या सफ़र पर निकलना।',
      'slotForEasy': 'जो काम पहले से शुरू है, उसे करते रहें।',
      'slotNotEasy': 'कोई ज़रूरी नया काम शुरू करना।',
      'slotForAmrit': 'लगभग हर ज़रूरी काम।',
      'slotForShubh': 'पूजा, घर-परिवार के कार्यक्रम और नई शुरुआत।',
      'slotForLabh': 'कारोबार, ख़रीद-बिक्री और पैसों के काम।',
      'slotForChar': 'सफ़र, बाहर के छोटे काम और रोज़ के काम।',
      'slotForFair': 'रोज़ के काम।',
      'slotForGood': 'कोई ज़रूरी काम शुरू करना।',
      'slotChoghadiya': '{name} चौघड़िया',
      'andWord': 'और',
      'muhurtaNoWindow': 'आज इस काम के लिए कोई अच्छा समय नहीं।',
      'muhurtaNoSunrise':
          'इस दिन यहाँ सूर्योदय नहीं होता, इसलिए दिखाने के लिए कोई अच्छा समय नहीं है।',
      'muhurta': 'मुहूर्त',
      'muhurtaIntro': 'काम चुनें, उसके लिए सबसे अच्छे दिन और समय देखें।',
      'taskTravel': 'यात्रा',
      'taskBusiness': 'नौकरी या व्यापार',
      'taskVehicle': 'वाहन',
      'taskHousewarming': 'गृह प्रवेश',
      'taskProperty': 'संपत्ति',
      'dcCardTitle': 'क्या कोई तारीख इसके लिए ठीक है?',
      'dcCardSub': 'यात्रा, विवाह, आयोजन, नौकरी और बहुत कुछ के लिए दिन जाँचें',
      'dcTitle': 'तारीख चुनें',
      'calOpenDay': 'यह दिन खोलें',
      'calSeeDay': 'यह दिन देखें',
      'calTools': 'उपकरण',
      'dcShort': 'तिथि जाँच',
      'calUnlockDay': 'यह दिन अनलॉक करें',
      'calUnlockTitle': 'महीने का हर दिन देखें',
      'calUnlockLine': 'सभी दिनों का स्कोर: प्रीमियम',
      'calUnlockScores': 'हर दिन का स्कोर अनलॉक करें',
      'calTodayPrefix': 'आज',
      'calFastsTool': 'व्रत और रिमाइंडर',
      'dcPlanning': 'आप क्या करने वाले हैं?',
      'dcWhich': 'कौन सी तारीख?',
      'taskMarriage': 'विवाह',
      'taskCelebration': 'उत्सव या आयोजन',
      'taskJob': 'इंटरव्यू या नई नौकरी',
      'taskStudy': 'कोर्स शुरू करना',
      'dcBest': 'इसके लिए बहुत अच्छा दिन है।',
      'dcGood': 'इसके लिए अच्छा दिन है।',
      'dcOkay': 'सामान्य दिन है। थोड़ी सावधानी से काम हो सकता है।',
      'dcAvoid': 'इसे टालना बेहतर है। कोई और तारीख ज़्यादा ठीक रहेगी।',
      'dcFullTitle': 'पूरा उत्तर देखें',
      'dcFullLine': 'शुभ समय, हर कारण और आस-पास के बेहतर दिन: प्रीमियम',
      'dcTaskLocked': 'यह विकल्प प्रीमियम में है।',
      'dcTimes': 'उस दिन के शुभ समय',
      'dcWhy': 'क्यों',
      'dcBetter': 'आस-पास के बेहतर दिन',
      'dcNote': 'पंचांग के नियमों से एक रुझान है, गारंटी नहीं।',
      'dcTara': 'आपका जन्म नक्षत्र भी देखा गया।',
      'rateBest': 'सर्वोत्तम',
      'rateGood': 'अच्छा',
      'rateOkay': 'ठीक',
      'rateAvoid': 'टालें',
      'muhurtaLocked': 'मुहूर्त प्रीमियम का हिस्सा है।',
      'muhurtaWhere': 'यह कहाँ होगा?',
      'useHomeCity': 'मेरा शहर ही रखें',
      'directionOfTravel': 'यात्रा की दिशा',
      'sounds': 'ध्वनि',
      'sceneSleep': 'नींद',
      'sceneSleepLine': 'गहरे विश्राम में उतरें।',
      'sceneFocus': 'एकाग्रता',
      'sceneFocusLine': 'सामने के काम के लिए स्थिर मन।',
      'sceneCalm': 'शांति',
      'sceneCalmLine': 'दिन को हल्का और शांत होने दें।',
      'whiteNoise': 'सफ़ेद शोर',
      'pinkNoise': 'गुलाबी शोर',
      'breatheIn': 'साँस भरें',
      'breatheOut': 'साँस छोड़ें',
      'timerOff': 'बंद',
      'minutesShort': '{n} मिनट',
      'dirEast': 'पूर्व',
      'dirSouth': 'दक्षिण',
      'dirWest': 'पश्चिम',
      'dirNorth': 'उत्तर',
      'muhurtaMore': 'और दिन दिखाएँ',
      'muhurtaNone': 'दिखाने के लिए कोई दिन नहीं।',
      'premium': 'AstroDaily प्रीमियम',
      'premiumSubtitle': 'आपका पूरा दिन, खुला हुआ',
      'unlockAll': 'सभी सुविधाएँ खोलें',
      'featHoroscope': 'राशिफल',
      'featPlanets': 'ग्रह',
      'featCalendar': 'कैलेंडर',
      'featMuhurta': 'मुहूर्त',
      'featShubh': 'शुभ समय',
      'featAsk': 'पूछें',
      'unitMonth': 'माह',
      'unitYear': 'वर्ष',
      'closeIt': 'बंद करें',
      'payTitle': 'सितारों के साथ\nअपने दिन की योजना बनाएँ',
      'paySub': 'हर शुभ समय, हर क्षेत्र, हर दिन। ध्रुव से कुछ भी पूछें।',
      'payChoose': 'अपना प्लान चुनें',
      'payWhat': 'आपको क्या मिलेगा',
      'payPeek': 'एक झलक',
      'planFree': 'मुफ़्त',
      'planForever': 'हमेशा',
      'planPerMonth': 'प्रति माह',
      'planPerYear': 'प्रति वर्ष',
      'planBest': 'सबसे किफ़ायती',
      'planApprox': '{price} प्रति माह',
      'pricesUnavailable': 'कीमतें लोड नहीं हो सकीं',
      'colFree': 'मुफ़्त',
      'colPremium': 'प्रीमियम',
      'rowAreas': 'करियर और धन',
      'rowAreasMore': 'प्रेम, स्वास्थ्य, मन',
      'rowTimes': 'शुभ और बचने के समय',
      'rowHoroscope': 'पूरा दैनिक राशिफल',
      'rowReminders': 'शुभ समय की याद',
      'rowAsk': 'ध्रुव से सवाल',
      'rowCalendar': 'आगे के दिनों का कैलेंडर',
      'rowPlanets': 'ग्रहों की कहानियाँ',
      'rowMore': 'तिथि जाँच और सभी साउंड',
      'valTeaser': 'झलक',
      'valLimit': 'रोज़ 3 मुफ़्त',
      'valFirstDay': 'पहले दिन 3, फिर रोज़ 1',
      'valMore': 'रोज़ 30',
      'valSome': 'कुछ',
      'valAll': 'सभी',
      'peekTimes': 'आज का शुभ समय',
      'peekTimesBody': 'जानें कब शुरू करें, हस्ताक्षर करें या यात्रा करें।',
      'peekSky': 'आगे का आकाश',
      'peekSkyBody': 'पूर्णिमा से पहले ही याद दिलाएँ।',
      'continueWith': '{plan} के साथ आगे बढ़ें · {price}',
      'startFreeTrial': 'मुफ़्त ट्रायल शुरू करें',
      'trialPriceOne': '1 दिन मुफ़्त, फिर {price}',
      'trialPrice': '{days} दिन मुफ़्त, फिर {price}',
      'planMonthly': 'मासिक',
      'planYearly': 'वार्षिक',
      'saveYearly': '{n}% की बचत',
      'renewNote':
          'अपने आप नवीनीकृत होता है। Google Play में कभी भी रद्द करें।',
      'subsUnavailable': 'सदस्यता अभी उपलब्ध नहीं है।',
      'youArePremium': 'आपके पास प्रीमियम है',
      'premiumRenews': 'नवीनीकरण: {d}',
      'premiumEnds': 'समाप्त: {d}',
      'premiumTrialEnds': 'मुफ़्त ट्रायल, समाप्त: {d}',
      'testStoreTitle': 'टेस्ट स्टोर',
      'testStoreBody':
          '{plan} {p} में खरीदें? यह एक टेस्ट है: कोई पैसा नहीं कटेगा।',
      'testCancel': 'नवीनीकरण रोकें (टेस्ट)',
      'testEnd': 'अभी समाप्त करें (टेस्ट)',
      'buy': 'खरीदें',
      'notNow': 'अभी नहीं',
      'unlockPremium': 'प्रीमियम से खोलें',
      'readFull': 'पूरा राशिफल प्रीमियम में पढ़ें',
      'lockedDay': 'कल के बाद के दिन प्रीमियम का हिस्सा हैं।',
      'seePremium': 'प्रीमियम देखें',
      'purchaseFailed': 'खरीदारी पूरी नहीं हो सकी। कृपया फिर कोशिश करें।',
      'paymentRefused':
          'पेमेंट नहीं हो पाया। किसी दूसरे UPI ऐप से फिर कोशिश करें, जैसे Paytm या PhonePe।',
      'premiumActive': 'प्रीमियम अब चालू है।',
      'skyTitle': 'आकाश',
      'skyAhead': 'आगे का आसमान',
      'skyRange': 'अगले 60 दिन · समय आपके फ़ोन की घड़ी के अनुसार',
      'skyAll': 'सभी',
      'skyRetro': 'वक्री-मार्गी',
      'skySigns': 'राशि परिवर्तन',
      'skyMoon': 'चंद्र पर्व',
      'skyThisWeek': 'इस सप्ताह',
      'skyKindIngress': 'राशि परिवर्तन',
      'skyKindRetrograde': 'वक्री होता है',
      'skyKindDirect': 'मार्गी होता है',
      'skyKindNew': 'अमावस्या',
      'skyKindFull': 'पूर्णिमा',
      'skyForYou': 'आपके लिए इसका मतलब',
      'skyHouse': 'भाव {n}',
      'skyDays': '{n} दिन में',
      'skyNone': 'यहाँ कुछ आने वाला नहीं है।',
      'skyNeedProfile':
          'हर घटना का आपके लिए क्या मतलब है, यह देखने के लिए अपना जन्म विवरण जोड़ें।',
      'skyLoadError': 'आसमान लोड नहीं हो सका। कनेक्शन जाँचकर फिर कोशिश करें।',
      'skyFromMoon': 'आपकी चंद्र राशि से गिना गया',
      'solarTitle': 'सौर मंडल',
      'solarHomeTitle': 'ग्रह, 3D में',
      'solarHomeSubtitle': 'सौर मंडल घुमाएँ और देखें आज कौन सा ग्रह कहाँ है',
      'solarSubtitle': 'ग्रहों को 3D में देखें',
      'solarLoadFailed': 'सौर मंडल शुरू नहीं हो सका। कृपया फिर कोशिश करें।',
      'solarCityTitle': 'अपने आकाश के लिए शहर चुनें',
      'solarCityFailed': 'उस शहर के निर्देशांक नहीं मिले। दूसरा शहर चुनें।',
      'accountDeleted': 'आपका खाता हटा दिया गया है।',
      'freePlan': 'मुफ़्त प्लान',
      'seeWhatPremiumAdds': 'देखें प्रीमियम में क्या मिलता है',
      'askSug1': 'मेरा आज का दिन कैसा रहेगा?',
      'askSug2': 'आज मेरे शुभ समय कौन से हैं?',
      'askSug3': 'मेरी कुंडली प्रेम के बारे में क्या कहती है?',
      'askSug4': 'मेरी वर्तमान दशा का क्या मतलब है?',
      'notSet': 'तय नहीं',
      'yourDay': 'आपका दिन',
      'exploreTitle': 'आपके लिए आगे',
      'exploreFastFallbackTitle': 'अगला व्रत',
      'exploreFastFallbackSub': 'एकादशी और व्रत',
      'exploreWeekTitle': 'आने वाला सप्ताह',
      'exploreWeekSub': 'आपके अगले 7 दिन',
      'exploreMuhurtaTitle': 'शुभ समय',
      'exploreMuhurtaSub': 'पूजा, यात्रा, खरीदारी',
      'exploreDateCheckTitle': 'तारीख जाँचें',
      'exploreDateCheckSub': 'क्या यह दिन शुभ है?',
      'exploreMatchTitle': 'प्रेम मिलान',
      'exploreMatchSub': 'दो कुंडलियाँ मिलाएँ',
      'exploreYogasTitle': 'आपके योग',
      'exploreYogasSub': 'आपकी कुंडली में क्या है',
      'showMe': 'दिखाएँ',
      'bubblePremiumNote': 'प्रीमियम सुविधा शामिल है',
      'bubbleOnDate': '{date} को {name} है।',
      'bubbleFastSoonSub': 'क्या देखना चाहेंगे पारण का समय कब है?',
      'bubbleFestivalSub': 'इस दिन के लिए पंचांग क्या कहता है, देखें।',
      'bubbleDashaTitle': '{planet} की दशा शुरू हुई है।',
      'bubbleDashaSub': 'देखें यह समय आपकी कुंडली में क्या दिखाता है।',
      'bubbleSolarTitle': 'देखें आज सभी ग्रह कहाँ हैं।',
      'bubbleSolarSub': '3D सौर मंडल घुमाकर देखें।',
      'bubbleMatchTitle': 'दो कुंडलियाँ कैसी मिलती हैं?',
      'bubbleMatchSub': '36 गुण मिलान आसानी से देखें।',
      'bubbleWeekTitle': 'अपने अगले 7 दिन देखें।',
      'bubbleWeekSub': 'आगे के बेहतर और हल्के दिन पहचानें।',
      'bubbleMuhurtaTitle': 'शुभ मुहूर्त देख रहे हैं?',
      'bubbleMuhurtaSub': 'पूजा, यात्रा या खरीदारी का चौघड़िया देखें।',
      'bubbleDateCheckTitle': 'कोई ख़ास काम तय कर रहे हैं?',
      'bubbleDateCheckSub': 'चुनें तारीख आपके काम के लिए कैसी है।',
      'bubbleYogasTitle': 'अपनी कुंडली के योग देखें।',
      'bubbleYogasSub': 'आपके जन्म चार्ट में बने मुख्य योग।',
      'bubbleDashaGenericTitle': 'अपनी जीवन दशाएँ देखें।',
      'bubbleDashaGenericSub': 'अभी कौन-सी दशा चल रही है, समझें।',
      'bubbleSkyTitle': 'आसमान में आगे क्या बदल रहा है?',
      'bubbleSkySub': 'पूर्णिमा, राशि परिवर्तन और वक्री ग्रह देखें।',
      'bubbleWorshipTitle': 'थोड़ा समय जप और मंत्र को दें।',
      'bubbleWorshipSub': 'आज के वार का मंत्र और 108 माला जप।',
      'bubbleSoundsTitle': 'शांत मंत्र और ध्वनियाँ सुनें।',
      'bubbleSoundsSub': 'मंत्र, ध्यान और नींद की ध्वनियाँ।',
      'bubbleVoiceTitle': 'ध्रुव से बोलकर बात करें।',
      'bubbleVoiceSub': 'चैट में माइक दबाकर आवाज़ से पूछें।',
      'bubblePhotoTitle': 'ध्रुव को तस्वीर दिखाएँ।',
      'bubblePhotoSub': 'चैट में कुंडली या हाथ की फोटो जोड़ें।',
      'notifMatchTitle': 'दो कुंडलियों का मिलान देखें',
      'notifMatchBody': 'किसी खास के साथ 36 गुण मिलान आसानी से देखें।',
      'notifMuhurtaTitle': 'आज का शुभ समय देखें',
      'notifMuhurtaBody': 'पूजा, यात्रा या नए काम के लिए सही समय चुनें।',
      'notifDateCheckTitle': 'कोई खास तारीख तय कर रहे हैं?',
      'notifDateCheckBody': 'जाँचें कि चुनी हुई तारीख आपके काम के लिए कैसी है।',
      'notifYogasTitle': 'अपनी कुंडली के योग देखें',
      'notifYogasBody': 'जानें आपकी जन्म कुंडली में कौन-से खास योग हैं।',
      'notifSolarTitle': 'आज 3D में ग्रह देखें',
      'notifSolarBody': 'सौर मंडल घुमाकर देखें आज हर ग्रह कहाँ है।',
      'matchThem': 'वे',
      'matchHeroTitle': 'आप दोनों का मेल कैसा है?',
      'matchHeroSubtitle': 'दोनों जन्म कुंडलियों से 36 गुणों का वैदिक मिलान',
      'matchWhatChecked': 'क्या देखा जाता है',
      'matchPointsLabel': 'गुण',
      'matchNeedDetailsLine': 'इसके लिए उनकी जन्म तारीख, समय और स्थान चाहिए',
      'matchAddDetails': 'उनका जन्म विवरण जोड़ें',
      'kootaGana': 'गण',
      'kootaGanaDesc': 'स्वभाव',
      'kootaBhakoot': 'भकूट',
      'kootaBhakootDesc': 'भावनात्मक बंधन',
      'kootaNadi': 'नाड़ी',
      'kootaNadiDesc': 'स्वास्थ्य, ऊर्जा',
      'kootaMaitri': 'ग्रह मैत्री',
      'kootaMaitriDesc': 'मन की मित्रता',
      'kootaYoni': 'योनि',
      'kootaYoniDesc': 'आत्मीयता',
      'kootaTara': 'तारा',
      'kootaTaraDesc': 'जन्म नक्षत्र',
      'kootaVashya': 'वश्य',
      'kootaVashyaDesc': 'आपसी प्रभाव',
      'kootaVarna': 'वर्ण',
      'kootaVarnaDesc': 'नज़रिया',
      'addPersonLead': 'उनका विवरण जोड़ें ताकि मिलान देख सकें',
      'addPersonReady': 'तैयार है। देखें आप और {name} का मेल कैसा है।',
      'personTheirName': 'उनका नाम',
      'personNameHint': 'नाम लिखें',
      'pickCityHint': 'शहर चुनें',
      'timeBirthHint': 'उनसे पूछें, या जन्म प्रमाणपत्र देखें।',
      'savedPrivately': 'आपके खाते में निजी रूप से सहेजा गया',
      'seeOurMatch': 'हमारा मिलान देखें',
      'decTitle': 'आपके मन में क्या है?',
      'decSub': 'जो बात आपसे सबसे ज़्यादा जुड़ती हो, उसे चुनें।',
      'decLove': 'प्यार और शादी',
      'decLoveLine': 'रिश्ते, शादी और नए साथी',
      'decJob': 'नौकरी या व्यापार',
      'decJobLine': 'नया कदम या बदलाव',
      'decMoney': 'पैसा',
      'decMoneyLine': 'खरीदना, बचत, कर्ज़',
      'decFamily': 'परिवार',
      'decFamilyLine': 'माता-पिता, बच्चे और घर',
      'decStudies': 'पढ़ाई',
      'decStudiesLine': 'परीक्षा, रिज़ल्ट, कोर्स',
      'decOther': 'कुछ और',
      'decOtherLine': 'खुद लिखें',
      'decDate': 'कोई तारीख',
      'decDateLink': 'कोई तारीख सोच रखी है?',
      'decOtherTitle': 'अपने शब्दों में ध्रुव को बताएँ',
      'decOtherHint': 'जैसे: क्या मेरा विदेश जाने का योग है?',
      'decOtherNote': 'हिंदी या अंग्रेज़ी में लिखें।',
      'decOtherIdeas': 'समझ नहीं आ रहा क्या लिखें?',
      'decIdeaAbroad': 'विदेश जाना',
      'decIdeaHome': 'घर खरीदना',
      'decIdeaChart': 'बस अपनी कुंडली जानना है',
      'decAsk': 'ध्रुव से पूछें',
      'decChange': 'बदलें',
      'decYes': 'हाँ, यही है',
      'decRewrite': 'इसे बदलना है',
      'decUnreached': 'ध्रुव तक बात नहीं पहुँची। कृपया फिर कोशिश करें।',
      'decLoveTitle': 'सबसे करीब कौन सा है?',
      'decSomeone': 'मेरे मन में कोई है',
      'decSomeoneLine': 'आगे: उनकी जन्म जानकारी जोड़ें',
      'decSingle': 'किसी से मिलने का इंतज़ार है',
      'decSingleLine': 'और कोई जानकारी नहीं चाहिए',
      'decTrouble': 'हमारे बीच परेशानी चल रही है',
      'decTroubleLine': 'ध्रुव के साथ इस पर बात करें',
      'decGetAnswer': 'जवाब देखें',
      'decFailed': 'आपका जवाब नहीं मिल सका। कृपया फिर कोशिश करें।',
      'decWhen': 'कब',
      'decSeeDates': 'मेरी तारीखें देखें',
      'decNoDates': 'आने वाले महीनों में कोई अच्छा दिन नहीं है।',
      'decYourAnswer': 'आपका जवाब',
      'hardHeadMarriage': 'देखें, शादी कब करें',
      'hardHeadJob': 'देखें, नौकरी कब लें',
      'hardHeadMoney': 'देखें, कदम कब उठाएँ',
      'hardHeadSingle': 'लोगों से मिलने के अच्छे दिन देखें',
      'hardHeadTrouble': 'साथ के अपने अच्छे दिन देखें',
      'hardHeadFamily': 'घर के लिए अपने अच्छे दिन देखें',
      'hardHeadStudies': 'देखें, कब शुरू करें',
      'hardHeadDate': 'अपनी सबसे अच्छी तारीखें और समय देखें',
      'hardSub': 'आपकी सबसे अच्छी तारीखें, और ध्रुव से कुछ भी पूछें',
      'hardFree': '{days} दिन मुफ़्त',
      'hardFreeOne': '1 दिन मुफ़्त',
      'hardThen': 'फिर {price} हर महीने',
      'hardPerMonth': '{price} हर महीने',
      'hardSubscribe': 'सदस्यता लें',
      'hardRenews': 'हर महीने अपने आप नवीनीकृत होता है। Google Play में कभी भी रद्द करें।',
      'hardPaidTrial': '{cost} में {days} दिन',
      'hardPaidTrialOne': '{cost} में 1 दिन',
      'startPaidTrial': '{cost} में ट्रायल शुरू करें',
      'thenPrice': 'फिर {price}',
      'paidTrialRenews': 'ट्रायल। पहला ऑटो-पे {d} को',
      'upiReceiver': 'आपके UPI ऐप में {name} नाम दिखेगा, जिन्होंने AstroDaily बनाया है।',
      'autopayNote': 'ऑटो-पे से अपने आप नवीनीकृत होता है।',
      'cancelAutopay': 'ऑटो-पे रद्द करें',
      'cancelAutopayTitle': 'ऑटो-पे रद्द करें?',
      'cancelAutopayBody': 'आगे कोई पैसा नहीं कटेगा। जितना भुगतान किया है, उतने समय तक Premium चालू रहेगा।',
      'keepAutopay': 'चालू रखें',
      'cancelAutopayDone': 'ऑटो-पे रद्द हो गया',
      'cancelAutopayFailed': 'रद्द नहीं हो पाया। फिर कोशिश करें।',
      'videoMute': 'आवाज़ बंद करें',
      'videoUnmute': 'आवाज़ चालू करें',
    },
  };

  /// For tests: every key present in English must have a non-empty Hindi value.
  static List<String> missingHindiKeys() => _all['en']!
      .keys
      .where((k) => (_all['hi']![k] ?? '').trim().isEmpty)
      .toList();
}
