import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/services/training/race_pacing_strategizer_service.dart';

void main() {
  group('RacePacingStrategizerService Tests', () {
    const service = RacePacingStrategizerService();

    test(
      'predictEquivalentsFromFiveK applies Riegel power-law scaling correctly',
      () {
        // 5K in 20 minutes (1200 seconds)
        const fiveK = Duration(minutes: 20);
        final predictions = service.predictEquivalentsFromFiveK(fiveK);

        expect(predictions.fiveK, equals(fiveK));

        // 10K prediction should be ~41:42 (around 2500s)
        expect(predictions.tenK.inMinutes, inInclusiveRange(41, 42));

        // Half marathon (~21.1 km) should be ~1:32 (around 5500s)
        expect(predictions.halfMarathon.inMinutes, inInclusiveRange(91, 93));

        // Marathon (~42.2 km) should be ~3:12 (around 11500s)
        expect(predictions.marathon.inMinutes, inInclusiveRange(191, 194));
      },
    );

    test(
      'generatePlan produces even pacing plan matching exact target time',
      () {
        final plan = service.generatePlan(
          raceDistanceKm: 10.0,
          targetTime: const Duration(minutes: 50),
          strategy: RacePacingStrategyType.evenPacing,
        );

        expect(plan.raceDistanceKm, equals(10.0));
        expect(plan.targetTime, equals(const Duration(minutes: 50)));
        expect(plan.strategyType, equals(RacePacingStrategyType.evenPacing));
        expect(plan.splits.length, equals(10));

        // Every split should have identical 300 s/km (5:00/km) target pace
        for (final split in plan.splits) {
          expect(split.targetPaceSecondsPerKm, closeTo(300.0, 0.5));
        }

        expect(plan.splits.last.cumulativeTime.inSeconds, closeTo(3000, 5));
        expect(plan.formattedAveragePace, equals('5:00/km'));
        expect(plan.tacticalBriefing, isNotEmpty);
      },
    );

    test(
      'generatePlan produces negative split plan accelerating in second half',
      () {
        final plan = service.generatePlan(
          raceDistanceKm: 10.0,
          targetTime: const Duration(minutes: 50),
          strategy: RacePacingStrategyType.negativeSplit,
        );

        expect(plan.splits.length, equals(10));

        // In negative split: First half pace is slower than second half pace
        final firstSplitPace = plan.splits.first.targetPaceSecondsPerKm;
        final lastSplitPace = plan.splits.last.targetPaceSecondsPerKm;

        expect(firstSplitPace, greaterThan(300.0)); // Slower opening
        expect(lastSplitPace, lessThan(300.0)); // Fast finish kick
        expect(firstSplitPace, greaterThan(lastSplitPace));

        // Cumulative time should still match target time within tolerance
        expect(plan.splits.last.cumulativeTime.inSeconds, closeTo(3000, 10));
        expect(plan.firstHalfTime, greaterThan(plan.secondHalfTime));
      },
    );

    test(
      'generatePlan adjusts pace based on elevation profile in grade-adjusted mode',
      () {
        // 5km course with a steep climb in km 2 and downhill in km 4
        final elevationChanges = [0.0, 35.0, 5.0, -30.0, -10.0];

        final plan = service.generatePlan(
          raceDistanceKm: 5.0,
          targetTime: const Duration(minutes: 25),
          strategy: RacePacingStrategyType.gradeAdjusted,
          elevationDeltaPerKm: elevationChanges,
        );

        expect(plan.splits.length, equals(5));

        final flatSplit = plan.splits[0].targetPaceSecondsPerKm;
        final uphillSplit = plan.splits[1].targetPaceSecondsPerKm;
        final downhillSplit = plan.splits[3].targetPaceSecondsPerKm;

        // Uphill split gives back time (slower pace) to preserve aerobic threshold
        expect(uphillSplit, greaterThan(flatSplit));

        // Downhill split takes back time (faster pace)
        expect(downhillSplit, lessThan(flatSplit));
      },
    );

    test('generatePlan assigns fueling cues for marathon distances', () {
      final plan = service.generatePlan(
        raceDistanceKm: 42.195,
        targetTime: const Duration(hours: 3, minutes: 30),
        strategy: RacePacingStrategyType.evenPacing,
      );

      // Fueling checkpoints at 5km, 10km, 15km, etc.
      expect(plan.splits[4].fuelingCue, isNotNull); // 5km
      expect(plan.splits[9].fuelingCue, isNotNull); // 10km
      expect(plan.splits[14].fuelingCue, isNotNull); // 15km
    });
  });
}
