import '../../core/i18n/strings.dart';

/// A home-screen widget the app offers. [preview] is the picture Android's own widget picker shows. [id] is what the
/// Android side knows it by (MainActivity). A new widget is one more entry here and there.
class HomeWidget {
  const HomeWidget({required this.id, required this.name, required this.preview, this.needsChart = false});
  final String id;
  final String Function(Strings) name;
  final String preview;
  final bool needsChart; // stays empty without a birth time and Premium
}

const _res = 'android/app/src/main/res/drawable-nodpi';

final homeWidgets = <HomeWidget>[
  HomeWidget(id: 'day', name: (s) => s.widgetDayName, preview: '$_res/day_widget_preview.png'),
  HomeWidget(id: 'planets', name: (s) => s.widgetPlanetsName, preview: '$_res/planet_widget_preview.png', needsChart: true),
];
