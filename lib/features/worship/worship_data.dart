import 'package:flutter/material.dart';

import 'worship_facts.dart';

/// One weekday's worship: the deity traditionally honoured that day, a short mantra with its meaning, the colour and
/// the usual offering. This is common tradition, not advice: families and regions differ, and the app says so.
/// A Hindi reader should check every Hindi line.
class Worship {
  const Worship({
    required this.weekday, // DateTime.weekday: Monday = 1 .. Sunday = 7
    required this.dayEn,
    required this.dayHi,
    required this.deityEn,
    required this.deityHi,
    required this.mantra,
    required this.roman,
    required this.meaningEn,
    required this.meaningHi,
    required this.colourEn,
    required this.colourHi,
    required this.offeringEn,
    required this.offeringHi,
    required this.sky,
    required this.glow,
  });
  final int weekday;
  final String dayEn, dayHi, deityEn, deityHi;
  final String mantra, roman; // Devanagari and the way it reads in English letters
  final String meaningEn, meaningHi, colourEn, colourHi, offeringEn, offeringHi;
  final List<Color> sky; // top and bottom of the background
  final Color glow;

  List<WorshipFact> get facts => worshipFacts[weekday]!;

  String day(String lang) => lang == 'hi' ? dayHi : dayEn;
  String deity(String lang) => lang == 'hi' ? deityHi : deityEn;
  String meaning(String lang) => lang == 'hi' ? meaningHi : meaningEn;
  String colour(String lang) => lang == 'hi' ? colourHi : colourEn;
  String offering(String lang) => lang == 'hi' ? offeringHi : offeringEn;

  /// The worship for a date (by its weekday).
  static Worship of(DateTime d) => all[d.weekday - 1];

  static const all = <Worship>[
    Worship(
      weekday: 1,
      dayEn: 'Monday', dayHi: 'सोमवार', deityEn: 'Shiva', deityHi: 'शिव जी',
      mantra: 'ॐ नमः शिवाय', roman: 'Om Namah Shivaya',
      meaningEn: 'I bow to Shiva, the calm within.', meaningHi: 'शांति के स्वरूप शिव को नमस्कार।',
      colourEn: 'White', colourHi: 'सफ़ेद',
      offeringEn: 'Water or milk, and bel leaves', offeringHi: 'जल या दूध, बेलपत्र',
      sky: [Color(0xFF0B1230), Color(0xFF2B3A6B)], glow: Color(0xFFE8EEFF),
    ),
    Worship(
      weekday: 2,
      dayEn: 'Tuesday', dayHi: 'मंगलवार', deityEn: 'Hanuman', deityHi: 'हनुमान जी',
      mantra: 'ॐ हनुमते नमः', roman: 'Om Hanumate Namah',
      meaningEn: 'I bow to Hanuman, strength and devotion.', meaningHi: 'बल और भक्ति के प्रतीक हनुमान जी को नमस्कार।',
      colourEn: 'Red or saffron', colourHi: 'लाल या केसरिया',
      offeringEn: 'Sindoor, red flowers, jaggery and gram', offeringHi: 'सिंदूर, लाल फूल, गुड़ और चना',
      sky: [Color(0xFF2A0E12), Color(0xFFB5472B)], glow: Color(0xFFFFB27A),
    ),
    Worship(
      weekday: 3,
      dayEn: 'Wednesday', dayHi: 'बुधवार', deityEn: 'Ganesha', deityHi: 'गणेश जी',
      mantra: 'ॐ गं गणपतये नमः', roman: 'Om Gam Ganapataye Namah',
      meaningEn: 'I bow to Ganesha, the remover of obstacles.', meaningHi: 'विघ्न हरने वाले गणेश जी को नमस्कार।',
      colourEn: 'Green', colourHi: 'हरा',
      offeringEn: 'Durva grass and a sweet such as modak', offeringHi: 'दूर्वा घास और मोदक जैसी कोई मिठाई',
      sky: [Color(0xFF0E2B22), Color(0xFF2A7A52)], glow: Color(0xFFFFF3B0),
    ),
    Worship(
      weekday: 4,
      dayEn: 'Thursday', dayHi: 'गुरुवार', deityEn: 'Vishnu', deityHi: 'विष्णु जी',
      mantra: 'ॐ नमो भगवते वासुदेवाय', roman: 'Om Namo Bhagavate Vasudevaya',
      meaningEn: 'I bow to the Lord who lives in all beings.', meaningHi: 'सबमें बसने वाले भगवान वासुदेव को नमस्कार।',
      colourEn: 'Yellow', colourHi: 'पीला',
      offeringEn: 'Yellow flowers, chana dal and jaggery', offeringHi: 'पीले फूल, चने की दाल और गुड़',
      sky: [Color(0xFF2B2108), Color(0xFFC9951F)], glow: Color(0xFFFFE08A),
    ),
    Worship(
      weekday: 5,
      dayEn: 'Friday', dayHi: 'शुक्रवार', deityEn: 'Lakshmi', deityHi: 'लक्ष्मी जी',
      mantra: 'ॐ श्रीं महालक्ष्म्यै नमः', roman: 'Om Shreem Mahalakshmyai Namah',
      meaningEn: 'I bow to Mahalakshmi, giver of abundance.', meaningHi: 'समृद्धि देने वाली महालक्ष्मी को नमस्कार।',
      colourEn: 'White or pink', colourHi: 'सफ़ेद या गुलाबी',
      offeringEn: 'Lotus or white flowers, and kheer', offeringHi: 'कमल या सफ़ेद फूल, और खीर',
      sky: [Color(0xFF2B1236), Color(0xFFB4568F)], glow: Color(0xFFFFD3E8),
    ),
    Worship(
      weekday: 6,
      dayEn: 'Saturday', dayHi: 'शनिवार', deityEn: 'Shani', deityHi: 'शनि देव',
      mantra: 'ॐ शं शनैश्चराय नमः', roman: 'Om Sham Shanaishcharaya Namah',
      meaningEn: 'I bow to Shani, the teacher of patience.', meaningHi: 'धैर्य सिखाने वाले शनि देव को नमस्कार।',
      colourEn: 'Dark blue or black', colourHi: 'गहरा नीला या काला',
      offeringEn: 'A sesame oil lamp and black sesame', offeringHi: 'तिल के तेल का दीपक और काले तिल',
      sky: [Color(0xFF080B1E), Color(0xFF1F2F66)], glow: Color(0xFFB9C6FF),
    ),
    Worship(
      weekday: 7,
      dayEn: 'Sunday', dayHi: 'रविवार', deityEn: 'Surya', deityHi: 'सूर्य देव',
      mantra: 'ॐ घृणि सूर्याय नमः', roman: 'Om Ghrini Suryaya Namah',
      meaningEn: 'I bow to the Sun, the giver of light.', meaningHi: 'प्रकाश देने वाले सूर्य देव को नमस्कार।',
      colourEn: 'Red or orange', colourHi: 'लाल या नारंगी',
      offeringEn: 'A little water offered to the rising Sun', offeringHi: 'उगते सूर्य को थोड़ा जल',
      sky: [Color(0xFF2B1608), Color(0xFFE0734A)], glow: Color(0xFFFFC48A),
    ),
  ];
}
