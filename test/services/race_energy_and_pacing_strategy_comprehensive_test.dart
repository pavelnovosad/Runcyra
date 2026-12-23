import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/models/race_pacing_fuel_models.dart';
import 'package:athletics_app/services/preferences/unit_preferences_service.dart';
import 'package:athletics_app/services/training/race_pacing_strategizer_service.dart';
import 'package:athletics_app/services/equipment_intelligence_service.dart';
import 'package:athletics_app/models/user_profile.dart';

void main() {
  group('RaceEnergyMatrix Bioenergetics & Wall Risk Calculations', () {
    test(
      'Marathon distance at race pace triggers Wall Risk (exhausts 450g glycogen tank)',
      () {
        final matrix = RaceEnergyMatrix.calculate(
          raceDistanceKm: 42.195,
          targetTime: const Duration(hours: 3, minutes: 30),
          runnerWeightKg: 72.0,
        );

        // Total calories should be approximately 72 * 42.195 * 0.95 ~ 2886 kcal
        expect(matrix.totalCaloriesKcal, greaterThan(2600));
        expect(matrix.totalCaloriesKcal, lessThan(3300));

        // At 3:30 marathon pace (approx 5:00/km), carb burn exceeds 450g total glycogen storage
        expect(matrix.totalCarbsBurnedGrams, greaterThan(450.0));
        expect(matrix.isWallRiskDetected, isTrue);

        // Fluid loss should be realistic (> 2 liters)
        expect(matrix.totalFluidLossMl, greaterThan(2000.0));
        expect(matrix.fluidIntakeRecommendedMl, greaterThan(1500.0));

        // Fueling schedule should provide stations every ~5-6km
        expect(matrix.fuelingSchedule.length, greaterThanOrEqualTo(6));

        // The station around 30km should recommend caffeine for central nervous system fatigue
        final lateStation = matrix.fuelingSchedule.firstWhere(
          (s) => s.km >= 30,
        );
        expect(lateStation.gelType.toLowerCase(), contains('kofein'));
      },
    );

    test(
      '10K race does not trigger Wall Risk due to sufficient glycogen reserves',
      () {
        final matrix = RaceEnergyMatrix.calculate(
          raceDistanceKm: 10.0,
          targetTime: const Duration(minutes: 45),
          runnerWeightKg: 68.0,
        );

        // Total carbs burned for 10K should be safely below the 450g ceiling (~130-220g)
        expect(matrix.totalCarbsBurnedGrams, lessThan(300.0));
        expect(matrix.isWallRiskDetected, isFalse);
      },
    );

    test(
      'Fueling schedule reflects race duration and distance appropriately',
      () {
        final matrixHalf = RaceEnergyMatrix.calculate(
          raceDistanceKm: 21.0975,
          targetTime: const Duration(hours: 1, minutes: 45),
          runnerWeightKg: 70.0,
        );

        // Half marathon should have 2-4 fueling stations
        expect(matrixHalf.fuelingSchedule.length, inInclusiveRange(2, 5));
        expect(matrixHalf.fuelingSchedule.first.km, inInclusiveRange(5, 7));
      },
    );
  });

  group('RacePacingStrategizerService Tactical Splits Pacing', () {
    const strategizer = RacePacingStrategizerService();

    test(
      'Even pacing generates identical splits matching target average pace exactly',
      () {
        const distanceKm = 10.0;
        const targetTime = Duration(minutes: 50); // 5:00 /km = 300 sec/km

        final plan = strategizer.generatePlan(
          raceDistanceKm: distanceKm,
          targetTime: targetTime,
          strategy: RacePacingStrategyType.evenPacing,
        );

        expect(plan.splits.length, equals(10));
        expect(plan.averagePaceSecondsPerKm, closeTo(300.0, 0.5));

        for (final split in plan.splits) {
          expect(split.targetPaceSecondsPerKm, closeTo(300.0, 1.0));
          expect(split.formattedPace, equals('5:00/km'));
        }

        // Total duration of final split matches 50:00 within rounding
        expect(plan.splits.last.cumulativeTime.inSeconds, closeTo(3000, 2));
      },
    );

    test(
      'RaceSplitTarget.formattedPace rolls over at 60s and honors imperial mode',
      () {
        final units = UnitPreferencesService.instance;
        addTearDown(units.clearCache);
        units.clearCache();

        const rolloverSplit = RaceSplitTarget(
          kmNumber: 1,
          targetPaceSecondsPerKm: 299.8,
          splitTime: Duration(seconds: 300),
          cumulativeTime: Duration(minutes: 4, seconds: 5),
          targetHeartRateZone: 3,
          targetPowerWatts: 280,
        );
        expect(rolloverSplit.formattedPace, '5:00/km');
        expect(rolloverSplit.formattedCumulativeTime, '4:05');

        units.isImperialNotifier.value = true;
        const steadySplit = RaceSplitTarget(
          kmNumber: 1,
          targetPaceSecondsPerKm: 300.0,
          splitTime: Duration(seconds: 300),
          cumulativeTime: Duration(hours: 1, minutes: 4, seconds: 5),
          targetHeartRateZone: 3,
          targetPowerWatts: 280,
        );
        expect(steadySplit.formattedPace, '8:03/mi');
        expect(steadySplit.formattedCumulativeTime, '1:04:05');
      },
    );

    test('Negative split starts conservative and finishes faster', () {
      const distanceKm = 10.0;
      const targetTime = Duration(minutes: 40); // 4:00 /km = 240 sec/km

      final plan = strategizer.generatePlan(
        raceDistanceKm: distanceKm,
        targetTime: targetTime,
        strategy: RacePacingStrategyType.negativeSplit,
      );

      expect(plan.splits.length, equals(10));

      // First kilometer should be slower than average (> 240 s)
      final firstKmPace = plan.splits.first.targetPaceSecondsPerKm;
      // Last kilometer should be faster than average (< 240 s)
      final lastKmPace = plan.splits.last.targetPaceSecondsPerKm;

      expect(firstKmPace, greaterThan(240.0));
      expect(lastKmPace, lessThan(240.0));
      expect(firstKmPace, greaterThan(lastKmPace));

      // Overall average pace must still match target within 1 second
      expect(plan.averagePaceSecondsPerKm, closeTo(240.0, 1.0));
      expect(plan.splits.last.cumulativeTime.inSeconds, closeTo(2400, 6));
    });

    test('Grade adjusted pacing adjusts pace for elevation deltas', () {
      const distanceKm = 5.0;
      const targetTime = Duration(minutes: 25); // 5:00 /km = 300 s/km
      // km 1 flat (0m), km 2 steep climb (+40m), km 3 flat (0m), km 4 steep descent (-40m), km 5 flat (0m)
      final elevationDeltas = [0.0, 40.0, 0.0, -40.0, 0.0];

      final plan = strategizer.generatePlan(
        raceDistanceKm: distanceKm,
        targetTime: targetTime,
        strategy: RacePacingStrategyType.gradeAdjusted,
        elevationDeltaPerKm: elevationDeltas,
      );

      expect(plan.splits.length, equals(5));

      final flatSplit = plan.splits[0];
      final uphillSplit = plan.splits[1];
      final downhillSplit = plan.splits[3];

      // Uphill requires giving back time (slower pace > 300 s/km)
      expect(
        uphillSplit.targetPaceSecondsPerKm,
        greaterThan(flatSplit.targetPaceSecondsPerKm),
      );

      // Downhill allows faster pace (< 300 s/km)
      expect(
        downhillSplit.targetPaceSecondsPerKm,
        lessThan(flatSplit.targetPaceSecondsPerKm),
      );
    });
  });

  group('Equipment Intelligence & Cushioning Decay Model', () {
    test(
      'Calculates foam cushioning degradation accurately across lifecycle',
      () {
        const service = EquipmentIntelligenceService();
        final now = DateTime.now();

        final freshItem = EquipmentItem(
          id: 'shoe_fresh',
          name: 'Nike Pegasus 41',
          category: EquipmentCategory.runningShoes,
          initialDistance: 100.0,
          maxDistanceKm: 800.0,
          addedAt: now,
        );

        final wornItem = EquipmentItem(
          id: 'shoe_worn',
          name: 'Saucony Endorphin Speed',
          category: EquipmentCategory.runningShoes,
          initialDistance: 450.0,
          maxDistanceKm: 800.0,
          addedAt: now,
        );

        final exhaustedItem = EquipmentItem(
          id: 'shoe_exhausted',
          name: 'Old Beater',
          category: EquipmentCategory.runningShoes,
          initialDistance: 850.0,
          maxDistanceKm: 800.0,
          addedAt: now,
        );

        final snapshot = service.build(
          equipment: [freshItem, wornItem, exhaustedItem],
          sessions: const [],
        );

        final statsFresh = snapshot.usageByEquipmentId['shoe_fresh']!;
        final statsWorn = snapshot.usageByEquipmentId['shoe_worn']!;
        final statsExhausted = snapshot.usageByEquipmentId['shoe_exhausted']!;

        expect(statsFresh.cushioningIntegrity, greaterThan(0.80));
        expect(statsWorn.cushioningIntegrity, inInclusiveRange(0.40, 0.65));
        expect(statsExhausted.cushioningIntegrity, equals(0.0));
        expect(statsExhausted.wearPercentage, greaterThanOrEqualTo(100.0));
        expect(snapshot.overloadedEquipmentIds, contains('shoe_exhausted'));
      },
    );
  });
}
