import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/analytics/analytics.dart';
import '../core/state/providers.dart';

void recordFeatureOpen(BuildContext context, String feature) {
  ProviderScope.containerOf(context, listen: false)
      .read(analyticsProvider)
      .event(AnalyticsEvent.featureOpen, {'feature': feature});
}

Future<void> openFeature(
  BuildContext context,
  String feature,
  WidgetBuilder builder,
) {
  recordFeatureOpen(context, feature);
  return Navigator.of(context).push(MaterialPageRoute<void>(builder: builder));
}
