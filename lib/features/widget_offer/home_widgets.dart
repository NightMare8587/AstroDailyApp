import '../../core/i18n/strings.dart';

/// A home-screen widget the app offers. [preview] is the picture Android's own widget picker shows. [id] is what the
/// Android side knows it by (MainActivity). A new widget is one more entry here and there.
class HomeWidget {
  const HomeWidget({required this.id, required this.name, required this.preview, this.previewHi, this.needsChart = false, this.needsProfile = false});
  final String id;
  final String Function(Strings) name;
  final String preview;
  final String? previewHi; // shown instead when the app is in Hindi
  String previewFor(String lang) => lang == 'hi' ? previewHi ?? preview : preview;
  final bool needsChart; // stays empty without a birth time and Premium
  final bool needsProfile; // stays empty without birth details
}

const _res = 'android/app/src/main/res/drawable-nodpi';
const _hi = 'android/app/src/main/res/drawable-hi-nodpi'; // also Android's picker on a Hindi phone

final homeWidgets = <HomeWidget>[
  HomeWidget(id: 'colour', name: (s) => s.widgetColourName, preview: '$_res/colour_widget_preview.png', previewHi: '$_hi/colour_widget_preview.png', needsProfile: true),
  HomeWidget(id: 'day', name: (s) => s.widgetDayName, preview: '$_res/day_widget_preview.png'),
  HomeWidget(id: 'planets', name: (s) => s.widgetPlanetsName, preview: '$_res/planet_widget_preview.png', needsChart: true),
];
