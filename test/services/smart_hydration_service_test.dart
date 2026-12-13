import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/services/nutrition/smart_hydration_service.dart';

void main() {
  group('SmartHydrationService Tests', () {
    const service = SmartHydrationService();

    test('calculateHeatIndex returns ambient temperature below 20C', () {
      final hiLow = service.calculateHeatIndex(15.0, 80.0);
      expect(hiLow, equals(15.0));

      final hiBorder = service.calculateHeatIndex(19.9, 90.0);
      expect(hiBorder, equals(19.9));
    });

    test(
      'calculateHeatIndex calculates elevated apparent temperature above 20C',
      () {
        // At 30°C and 75% humidity, apparent heat index is significantly higher
        final hiHumid = service.calculateHeatIndex(30.0, 75.0);
        expect(hiHumid, greaterThan(34.0));
        expect(hiHumid, lessThan(45.0));

        // At 35°C and 80% humidity, extreme thermal stress
        final hiExtreme = service.calculateHeatIndex(35.0, 80.0);
        expect(hiExtreme, greaterThan(45.0));
      },
    );

    test(
      'classifyHeatRisk categorizes risk levels according to thresholds',
      () {
        expect(service.classifyHeatRisk(22.0), equals(HeatIndexRisk.normal));
        expect(service.classifyHeatRisk(26.9), equals(HeatIndexRisk.normal));
        expect(service.classifyHeatRisk(27.0), equals(HeatIndexRisk.caution));
        expect(service.classifyHeatRisk(31.9), equals(HeatIndexRisk.caution));
        expect(
          service.classifyHeatRisk(32.0),
          equals(HeatIndexRisk.extremeCaution),
        );
        expect(
          service.classifyHeatRisk(37.9),
          equals(HeatIndexRisk.extremeCaution),
        );
        expect(service.classifyHeatRisk(38.0), equals(HeatIndexRisk.danger));
        expect(service.classifyHeatRisk(45.0), equals(HeatIndexRisk.danger));
      },
    );

    test(
      'calculateHydrationPlan generates comprehensive hydration parameters',
      () {
        final plan = service.calculateHydrationPlan(
          bodyWeightKg: 70.0,
          estimatedDuration: const Duration(hours: 2),
          averageSpeedKmh: 12.0,
          ambientTemperatureC: 28.0,
          relativeHumidityPercent: 65.0,
          isSunny: true,
        );

        expect(plan.sweatRateMlPerHour, greaterThan(600.0));
        expect(plan.sweatRateMlPerHour, lessThan(2500.0));
        expect(
          plan.totalFluidRequiredMl,
          lessThanOrEqualTo(plan.sweatRateMlPerHour * 2.0),
        );
        expect(
          plan.totalFluidRequiredMl,
          greaterThan(plan.sweatRateMlPerHour * 1.4),
        );
        expect(plan.sodiumLossMgPerHour, greaterThan(400.0));
        expect(plan.drinkingIntervalMinutes, inInclusiveRange(10, 20));
        expect(plan.sipVolumeMl, inInclusiveRange(100.0, 300.0));
        // For a 2-hour workout, carbs should be 30-60 g/h
        expect(plan.carbsPerHourGrams, inInclusiveRange(30.0, 60.0));
        expect(plan.actionableTips, isNotEmpty);

        // JSON serialization check
        final json = plan.toJson();
        expect(json['sweatRateMlPerHour'], equals(plan.sweatRateMlPerHour));
        expect(json['heatRisk'], equals(plan.heatRisk.name));
        expect(json['actionableTips'], isA<List>());
      },
    );

    test(
      'calculateHydrationPlan scales appropriately for short high-heat runs',
      () {
        final plan = service.calculateHydrationPlan(
          bodyWeightKg: 80.0,
          estimatedDuration: const Duration(minutes: 30),
          averageSpeedKmh: 14.0,
          ambientTemperatureC: 34.0,
          relativeHumidityPercent: 70.0,
        );

        expect(
          plan.heatRisk,
          isIn([HeatIndexRisk.extremeCaution, HeatIndexRisk.danger]),
        );
        // Under 45 minutes, carbs are minimal/zero
        expect(plan.carbsPerHourGrams, equals(0.0));
        expect(
          plan.totalFluidRequiredMl,
          lessThanOrEqualTo(plan.sweatRateMlPerHour * 0.5),
        );
        expect(
          plan.totalFluidRequiredMl,
          greaterThan(plan.sweatRateMlPerHour * 0.35),
        );
      },
    );

    test(
      'calculateCarbLoadingPlan tailors preparation duration and daily targets',
      () {
        // 1. Marathon
        final marathonPlan = service.calculateCarbLoadingPlan(
          raceDistanceKm: 42.195,
          bodyWeightKg: 70.0,
        );
        expect(marathonPlan.loadingDurationDays, equals(3));
        expect(marathonPlan.carbsPerKgBodyWeight, equals(9.5));
        expect(marathonPlan.dailyCarbsGrams, equals(70.0 * 9.5));
        expect(marathonPlan.recommendedSources, isNotEmpty);
        expect(marathonPlan.strategicReminders, isNotEmpty);

        // 2. Half Marathon
        final halfPlan = service.calculateCarbLoadingPlan(
          raceDistanceKm: 21.0975,
          bodyWeightKg: 65.0,
        );
        expect(halfPlan.loadingDurationDays, equals(2));
        expect(halfPlan.carbsPerKgBodyWeight, equals(8.0));
        expect(halfPlan.dailyCarbsGrams, equals(65.0 * 8.0));

        // 3. 10K
        final tenPlan = service.calculateCarbLoadingPlan(
          raceDistanceKm: 10.0,
          bodyWeightKg: 70.0,
        );
        expect(tenPlan.loadingDurationDays, equals(1));
        expect(tenPlan.carbsPerKgBodyWeight, equals(6.5));

        // 4. 5K (standard diet)
        final fivePlan = service.calculateCarbLoadingPlan(
          raceDistanceKm: 5.0,
          bodyWeightKg: 70.0,
        );
        expect(fivePlan.loadingDurationDays, equals(1));
        expect(fivePlan.carbsPerKgBodyWeight, equals(5.0));
      },
    );
  });
}
