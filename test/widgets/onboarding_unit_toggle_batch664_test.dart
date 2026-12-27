import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'AppleRunnerOnboardingScreen unit toggles preserve localized Label in Name',
    () {
      final src = File(
        'lib/screens/onboarding/apple_runner_onboarding_screen.dart',
      ).readAsStringSync();
      expect(src, isNot(contains("label: 'Metric'")));
      expect(src, isNot(contains("label: 'Imperial'")));
      expect(src, contains("'Metric (km)'.tr(context)"));
      expect(src, contains("'Imperial (mi)'.tr(context)"));
      expect(
        src,
        contains('selected: !UnitPreferencesService.instance.isImperial'),
      );
      expect(
        src,
        contains('selected: UnitPreferencesService.instance.isImperial'),
      );
    },
  );
}
