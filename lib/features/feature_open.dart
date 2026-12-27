import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/analytics/analytics.dart';
import '../core/discovery/discovery_service.dart';
import '../core/state/providers.dart';

void recordFeatureOpen(BuildContext context, String feature, {String? source}) {
  final container = ProviderScope.containerOf(context, listen: false);
  container.read(analyticsProvider).event(AnalyticsEvent.featureOpen, {
    'feature': feature,
    'source': ?source,
  });
  try {
    container.read(discoveryProvider.notifier).markOpened(feature);
  } catch (_) {}
}

Future<void> openFeature(
  BuildContext context,
  String feature,
  WidgetBuilder builder, {
  String? source,
}) {
  recordFeatureOpen(context, feature, source: source);
  return Navigator.of(context).push(MaterialPageRoute<void>(builder: builder));
}
