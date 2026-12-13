import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:fit_tool/fit_tool.dart';
import 'package:athletics_app/models/training_plan.dart';
import 'package:athletics_app/services/sync/wearable_workout_sync_service.dart';

void main() {
  group('Garmin Workout Export and Synchronization', () {
    test(
      'generates valid binary Garmin workout FIT file with FIT protocol signature',
      () {
        final workout = WearableStructuredWorkout(
          id: 'test_wkt_1',
          title: 'Intervals 6x400m Tempo',
          description: 'Test workout for Garmin',
          sportType: TrainingType.intervals,
          scheduledDate: DateTime(2026, 10, 26, 18, 0),
          steps: const [
            StructuredWorkoutStep(
              id: 'step_1',
              stepType: WorkoutStepType.warmup,
              name: 'Rozklus',
              distanceMeters: 1500,
              targetType: TargetType.heartRateZone,
              targetLow: 120,
              targetHigh: 145,
            ),
            StructuredWorkoutStep(
              id: 'step_2',
              stepType: WorkoutStepType.interval,
              name: '400m Rychle',
              distanceMeters: 400,
              targetType: TargetType.pace,
              targetLow: 215, // 3:35 /km
              targetHigh: 230, // 3:50 /km
              repeatCount: 6,
            ),
            StructuredWorkoutStep(
              id: 'step_3',
              stepType: WorkoutStepType.recovery,
              name: 'Meziklus 200m',
              distanceMeters: 200,
              targetType: TargetType.heartRateZone,
              targetLow: 110,
              targetHigh: 135,
              repeatCount: 6,
            ),
            StructuredWorkoutStep(
              id: 'step_4',
              stepType: WorkoutStepType.cooldown,
              name: 'Vyklus',
              distanceMeters: 1200,
              targetType: TargetType.heartRateZone,
              targetLow: 115,
              targetHigh: 135,
            ),
          ],
        );

        final bytes = workout.toGarminFitBytes();

        expect(bytes, isNotEmpty);
        expect(bytes.length, greaterThan(14));

        // Check .FIT header signature at byte 8-11: '.FIT'
        final signature = String.fromCharCodes(bytes.sublist(8, 12));
        expect(signature, equals('.FIT'));

        // Verify it can be decoded back by fit_tool
        final decoded = FitFile.fromBytes(Uint8List.fromList(bytes));
        expect(decoded.header.recordsSize, greaterThan(0));
      },
    );

    test(
      'toGarminConnectPayload generates exact Garmin Connect Training API structure',
      () {
        final workout = WearableStructuredWorkout(
          id: 'wkt_garmin_api',
          title: 'Runcyra Tempový běh 8 km',
          description: 'Anaerobní práh a tempová vytrvalost',
          sportType: TrainingType.tempoRun,
          scheduledDate: DateTime(2026, 10, 27, 7, 0),
          steps: const [
            StructuredWorkoutStep(
              id: 's1',
              stepType: WorkoutStepType.warmup,
              name: 'Rozklus',
              distanceMeters: 1500,
              targetType: TargetType.heartRateZone,
              targetLow: 125,
              targetHigh: 142,
            ),
            StructuredWorkoutStep(
              id: 's2',
              stepType: WorkoutStepType.interval,
              name: 'Tempový blok',
              distanceMeters: 5000,
              targetType: TargetType.pace,
              targetLow: 250, // 4:10 /km
              targetHigh: 260, // 4:20 /km
            ),
            StructuredWorkoutStep(
              id: 's3',
              stepType: WorkoutStepType.cooldown,
              name: 'Výklus',
              distanceMeters: 1500,
              targetType: TargetType.heartRateZone,
              targetLow: 115,
              targetHigh: 135,
            ),
          ],
        );

        final payload = workout.toGarminConnectPayload();

        // Top-level Garmin schema validation
        expect(payload['workoutName'], equals('Runcyra Tempový běh 8 km'));
        expect(payload['sportType']['sportTypeId'], equals(1));
        expect(payload['sportType']['sportTypeKey'], equals('running'));
        expect(payload['subSportType']['subSportTypeKey'], equals('generic'));

        // Segments validation
        final segments = payload['workoutSegments'] as List;
        expect(segments.length, equals(1));
        final steps = segments[0]['workoutSteps'] as List;
        expect(steps.length, equals(3));

        // Step 1: Warmup
        final warmup = steps[0];
        expect(warmup['type'], equals('ExecutableStepDTO'));
        expect(warmup['stepType']['stepTypeKey'], equals('warmup'));
        expect(warmup['endCondition']['conditionTypeKey'], equals('distance'));
        expect(warmup['endConditionValue'], equals(1500.0));
        expect(warmup['targetType']['targetTypeKey'], equals('heart.rate'));
        expect(warmup['targetValueLow'], equals(125.0));
        expect(warmup['targetValueHigh'], equals(142.0));

        // Step 2: Tempo interval with pace in m/s
        final tempo = steps[1];
        expect(tempo['type'], equals('ExecutableStepDTO'));
        expect(tempo['stepType']['stepTypeKey'], equals('interval'));
        expect(tempo['endCondition']['conditionTypeKey'], equals('distance'));
        expect(tempo['endConditionValue'], equals(5000.0));
        expect(tempo['targetType']['targetTypeKey'], equals('speed'));
        // 1000m / 260s = 3.846 m/s, 1000m / 250s = 4.0 m/s
        expect(tempo['targetValueLow'], closeTo(3.846, 0.01));
        expect(tempo['targetValueHigh'], closeTo(4.0, 0.01));

        // Step 3: Cooldown
        final cooldown = steps[2];
        expect(cooldown['type'], equals('ExecutableStepDTO'));
        expect(cooldown['stepType']['stepTypeKey'], equals('cooldown'));
      },
    );

    test(
      'toGarminConnectPayload creates RepeatGroupDTO for repeated intervals',
      () {
        final workout = WearableWorkoutSyncService.instance
            .buildFromPlannedSession(
              title: '6x 400m Intervaly',
              type: TrainingType.intervals,
              date: DateTime.now(),
              targetPaceSecondsPerKm: 240, // 4:00/km
            );

        final payload = workout.toGarminConnectPayload();
        final steps = payload['workoutSegments'][0]['workoutSteps'] as List;

        // Warmup + RepeatGroup + Cooldown = 3 top-level steps
        expect(steps.length, equals(3));

        final repeatGroup = steps[1];
        expect(repeatGroup['type'], equals('RepeatGroupDTO'));
        expect(repeatGroup['stepType']['stepTypeKey'], equals('repeat'));
        expect(repeatGroup['numberOfIterations'], equals(6));

        final nestedSteps = repeatGroup['workoutSteps'] as List;
        expect(nestedSteps.length, equals(2));
        expect(nestedSteps[0]['stepType']['stepTypeKey'], equals('interval'));
        expect(nestedSteps[1]['stepType']['stepTypeKey'], equals('recovery'));
      },
    );

    test(
      'toGarminTcxXml produces standard Garmin Training Center Database XML',
      () {
        final workout = WearableWorkoutSyncService.instance
            .buildFromPlannedSession(
              title: 'Tempový běh 10 km',
              type: TrainingType.tempoRun,
              date: DateTime.now(),
              distanceKm: 10.0,
            );

        final xml = workout.toGarminTcxXml();
        expect(xml, contains('TrainingCenterDatabase'));
        expect(xml, contains('<Workout Sport="Running">'));
        expect(xml, contains('<Name>Tempový běh 10 km</Name>'));
        expect(xml, contains('<Step xsi:type="Step_t">'));
        expect(xml, contains('</TrainingCenterDatabase>'));
      },
    );

    test('buildFromPlannedWorkout converts interval segments correctly', () {
      final planned = PlannedWorkout(
        id: 'plan_1',
        day: WeekDay.tuesday,
        type: TrainingType.intervals,
        title: '5x 1km @ 3:50',
        plannedDistance: 9.0,
        intervals: const [
          IntervalSegment(distance: 1.0, paceSeconds: 230, restSeconds: 90),
          IntervalSegment(distance: 1.0, paceSeconds: 230, restSeconds: 90),
          IntervalSegment(distance: 1.0, paceSeconds: 230, restSeconds: 90),
          IntervalSegment(distance: 1.0, paceSeconds: 230, restSeconds: 90),
          IntervalSegment(distance: 1.0, paceSeconds: 230, restSeconds: 90),
        ],
      );

      final structured = WearableWorkoutSyncService.instance
          .buildFromPlannedWorkout(planned);
      expect(structured.title, equals('5x 1km @ 3:50'));
      expect(structured.steps.length, greaterThan(5));
      expect(structured.steps.first.stepType, equals(WorkoutStepType.warmup));
      expect(structured.steps.last.stepType, equals(WorkoutStepType.cooldown));
    });
  });
}
