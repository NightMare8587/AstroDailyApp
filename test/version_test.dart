import 'dart:io';

import 'package:astrodaily/core/config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AppConfig.appVersion matches pubspec.yaml, so the once-per-version rating rule stays correct', () {
    final line = File('pubspec.yaml').readAsLinesSync().firstWhere((l) => l.startsWith('version:'));
    expect(AppConfig.appVersion, line.split(':').last.trim());
  });
}
