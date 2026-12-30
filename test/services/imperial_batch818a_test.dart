import 'dart:io';

import 'package:athletics_app/services/preferences/unit_preferences_service.dart';
import 'package:athletics_app/widgets/whoop/habit_impact_analytics_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => UnitPreferencesService.instance.clearCache());

  test('formatTemperatureDelta converts Celsius deltas to Fahrenheit', () {
    final prefs = UnitPreferencesService.instance;
    prefs.isImperialNotifier.value = false;
    expect(prefs.formatTemperatureDelta(0.3), '+0.3 °C');
    expect(prefs.formatTemperatureDelta(-0.5), '-0.5 °C');

    prefs.isImperialNotifier.value = true;
    expect(prefs.formatTemperatureDelta(0.3), '+0.5 °F');
    expect(prefs.formatTemperatureDelta(-1.0), '-1.8 °F');
  });

  test(
    'HabitCorrelationData.metricPills converts +0.3 °C in imperial mode',
    () {
      final heavyMeal = HabitImpactAnalyticsSheet.defaultCorrelations
          .firstWhere((c) => c.key == 'heavy_meal');
      UnitPreferencesService.instance.isImperialNotifier.value = false;
      expect(heavyMeal.metricPills.any((p) => p.contains('+0.3 °C')), isTrue);

      UnitPreferencesService.instance.isImperialNotifier.value = true;
      expect(heavyMeal.metricPills.any((p) => p.contains('+0.5 °F')), isTrue);
      expect(heavyMeal.metricPills.any((p) => p.contains('°C')), isFalse);
    },
  );

  test('Batch 818a core screens delegate units to UnitPreferencesService', () {
    final scrubber = File(
      'lib/widgets/training/interactive_route_scrubber_card.dart',
    ).readAsStringSync();
    expect(scrubber, contains('formatDistance(distKm, decimals: 1)'));
    expect(scrubber, contains('formatElevation(elevMeters)'));

    final onboarding = File(
      'lib/screens/onboarding/apple_runner_onboarding_screen.dart',
    ).readAsStringSync();
    expect(
      onboarding,
      isNot(
        contains(
          "semanticFormatterCallback: (double v) =>\n                          '\${v.toStringAsFixed(1)} km'",
        ),
      ),
    );

    final planner = File(
      'lib/screens/map/mapy_route_planner_screen.dart',
    ).readAsStringSync();
    expect(
      planner,
      isNot(
        contains(
          "semanticFormatterCallback: (double v) =>\n                          '\${v.toStringAsFixed(1)} km'",
        ),
      ),
    );

    final comparison = File(
      'lib/screens/training/workout_comparison_screen.dart',
    ).readAsStringSync();
    expect(
      comparison,
      contains('UnitPreferencesService.instance.distanceUnit'),
    );

    final gym = File(
      'lib/screens/training/live_gym_workout_screen.dart',
    ).readAsStringSync();
    expect(gym, contains('UnitPreferencesService.instance.weightUnit'));
  });
}
