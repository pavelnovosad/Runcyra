import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/models/training/exercise_models.dart';
import 'package:athletics_app/models/training/structured_interval_models.dart';
import 'package:athletics_app/models/training/training_plan_scan_models.dart';
import 'package:athletics_app/models/training_plan.dart';
import 'package:athletics_app/services/training/exercise_catalog.dart';
import 'package:athletics_app/services/training/ocr/ocr_text_normalizer.dart';
import 'package:athletics_app/services/training/export/watch_export_bridge.dart';
import 'package:athletics_app/services/training/parsers/offline_workout_parser.dart';
import 'package:athletics_app/services/training/parsers/training_plan_parser.dart';

void main() {
  group('MODUL 1: Exercise Catalog & Fuzzy Matcher', () {
    final catalog = ExerciseCatalog.instance;

    test(
      'catalog contains at least 50 exercises with primary and secondary muscles',
      () {
        expect(ExerciseCatalog.allExercises.length, greaterThanOrEqualTo(50));
        for (final ex in ExerciseCatalog.allExercises) {
          expect(ex.id, isNotEmpty);
          expect(ex.czechName, isNotEmpty);
          expect(ex.englishName, isNotEmpty);
          expect(ex.aliases, isNotEmpty);
          expect(ex.primaryMuscle, isNotNull);
        }
      },
    );

    test('finds exact and slang matches for common gym exercises', () {
      expect(catalog.findExercise('bench')?.id, equals('bench_press'));
      expect(catalog.findExercise('benč')?.id, equals('bench_press'));
      expect(catalog.findExercise('dřepy')?.id, equals('barbell_back_squat'));
      expect(catalog.findExercise('mrtvola')?.id, equals('deadlift'));
      expect(catalog.findExercise('mrtvý tah')?.id, equals('deadlift'));
      expect(catalog.findExercise('shyby')?.id, equals('pull_ups'));
      expect(
        catalog.findExercise('tlaky jr')?.id,
        equals('incline_dumbbell_press'),
      );
      expect(
        catalog.findExercise('biceps zdvih')?.id,
        equals('barbell_biceps_curl'),
      );
      expect(
        catalog.findExercise('francouzský tlak')?.id,
        equals('skull_crushers'),
      );
      expect(catalog.findExercise('legpress')?.id, equals('leg_press'));
    });
  });

  group('MODUL 1: Offline Gym Workout Parser (Whiteboard Test Cases)', () {
    final parser = OfflineWorkoutParser();

    const sampleWhiteboardText = '''
Bench 80kg 4x8
Dřep: 100 3x5
Tlaky JR 24kg 3x10
Mrtvý tah 140kg 5-5-5
Bicepsový zdvih 16kg 3x12
Shyby 4x10
''';

    test(
      'accurately parses exercises, sets, reps, and weights from whiteboard photo text',
      () {
        final workout = parser.parse(sampleWhiteboardText);

        expect(workout.exercises.length, equals(6));

        // 1. Bench 80kg 4x8
        final bench = workout.exercises[0];
        expect(bench.id, equals('bench_press'));
        expect(bench.primaryMuscle, equals(MuscleGroup.chest));
        expect(bench.secondaryMuscles, contains(MuscleGroup.triceps));
        expect(bench.sets.length, equals(4));
        expect(
          bench.sets.every((s) => s.weight == 80.0 && s.reps == 8),
          isTrue,
        );
        expect(bench.totalVolumeKg, equals(80.0 * 4 * 8)); // 2560 kg

        // 2. Dřep: 100 3x5
        final squat = workout.exercises[1];
        expect(squat.id, equals('barbell_back_squat'));
        expect(squat.primaryMuscle, equals(MuscleGroup.quadriceps));
        expect(squat.sets.length, equals(3));
        expect(squat.sets.first.weight, equals(100.0));
        expect(squat.sets.first.reps, equals(5));

        // 3. Tlaky JR 24kg 3x10
        final dbPress = workout.exercises[2];
        expect(dbPress.id, equals('incline_dumbbell_press'));
        expect(dbPress.sets.length, equals(3));
        expect(dbPress.sets.first.weight, equals(24.0));
        expect(dbPress.sets.first.reps, equals(10));

        // 4. Mrtvý tah 140kg 5-5-5
        final deadlift = workout.exercises[3];
        expect(deadlift.id, equals('deadlift'));
        expect(deadlift.primaryMuscle, equals(MuscleGroup.back));
        expect(deadlift.sets.length, equals(3));
        expect(deadlift.sets.first.weight, equals(140.0));
        expect(deadlift.sets.first.reps, equals(5));

        // 5. Bicepsový zdvih 16kg 3x12
        final curl = workout.exercises[4];
        expect(curl.id, equals('barbell_biceps_curl'));
        expect(curl.primaryMuscle, equals(MuscleGroup.biceps));
        expect(curl.sets.length, equals(3));
        expect(curl.sets.first.weight, equals(16.0));
        expect(curl.sets.first.reps, equals(12));

        // 6. Shyby 4x10 (bodyweight)
        final pullups = workout.exercises[5];
        expect(pullups.id, equals('pull_ups'));
        expect(pullups.primaryMuscle, equals(MuscleGroup.lats));
        expect(pullups.isBodyweight, isTrue);
        expect(pullups.sets.length, equals(4));
        expect(pullups.sets.first.reps, equals(10));
        expect(pullups.sets.first.weight, equals(0.0));

        // Verify Total Volume
        expect(workout.totalVolumeKg, greaterThan(6000));
        expect(
          workout.totalSetsCount,
          equals(4 + 3 + 3 + 3 + 3 + 4),
        ); // 20 sets

        // Verify Muscle Load Distribution
        final dist = workout.muscleLoadDistribution;
        expect(dist.containsKey(MuscleGroup.chest), isTrue);
        expect(dist.containsKey(MuscleGroup.quadriceps), isTrue);
        expect(dist.containsKey(MuscleGroup.back), isTrue);
        expect(dist.containsKey(MuscleGroup.biceps), isTrue);
        expect(dist.containsKey(MuscleGroup.lats), isTrue);
      },
    );

    test(
      'serializes parsed workout to structured JSON and restores correctly',
      () {
        final workout = parser.parse(sampleWhiteboardText);
        final jsonMap = workout.toJson();
        final jsonString = jsonEncode(jsonMap);

        expect(jsonString, isNotEmpty);

        final decoded = ScannedGymWorkout.fromJson(
          jsonDecode(jsonString) as Map<String, dynamic>,
        );
        expect(decoded.exercises.length, equals(workout.exercises.length));
        expect(decoded.totalVolumeKg, equals(workout.totalVolumeKg));
        expect(decoded.totalSetsCount, equals(workout.totalSetsCount));
      },
    );
  });

  group('MODUL 2: Training Plan & Structured Interval Parser', () {
    final planParser = TrainingPlanParser();

    test('parses complex structured interval workout phrase', () {
      const intervalPhrase =
          'Rozklus 2 km + 6x 1000m v tempu 3:55/km s meziklusem 90s + výklus 2 km';

      final intervalWorkout = planParser.parseStructuredIntervals(
        intervalPhrase,
      );
      expect(intervalWorkout, isNotNull);

      // Warmup check
      expect(intervalWorkout!.warmup, isNotNull);
      expect(intervalWorkout.warmup!.distanceMeters, equals(2000.0));

      // Repeat Block check
      expect(intervalWorkout.repeatBlocks.length, equals(1));
      final block = intervalWorkout.repeatBlocks.first;
      expect(block.repeatCount, equals(6));
      expect(block.steps.length, equals(2));

      // Work step check: 1000m @ 3:55/km (235 sec/km)
      final workStep = block.workStep!;
      expect(workStep.distanceMeters, equals(1000.0));
      expect(workStep.target.type, equals(StepTargetType.pace));
      expect(workStep.target.lowValue, equals(230.0)); // 235 - 5s tolerance
      expect(workStep.target.highValue, equals(240.0));

      // Recovery step check: 90s
      final recStep = block.recoveryStep!;
      expect(recStep.durationSeconds, equals(90));

      // Cooldown check
      expect(intervalWorkout.cooldown, isNotNull);
      expect(intervalWorkout.cooldown!.distanceMeters, equals(2000.0));

      // Total distance: 2km + (6 * 1000m) + 2km = 10.0 km
      expect(intervalWorkout.totalDistanceKm, equals(10.0));
    });

    test(
      'parses full weekly coach schedule into scheduled days with specialization',
      () {
        const weeklyCoachSchedule = '''
Po: 8 km volný běh
Út: Posilovna - vršek těla
St: Rozklus 2 km + 6x 1000m v tempu 3:55/km s meziklusem 90s + výklus 2 km
Čt: Volno / regenerace
Pá: 10 km tempo 4:15/km
So: Posilovna nohy + core
Ne: Dlouhý běh 18 km volně
''';

        final plan = planParser.parse(
          weeklyCoachSchedule,
          specialization: PlanSpecialization.tenKmPace,
        );

        expect(plan.days.length, equals(7));

        // Monday: Easy run 8 km
        final monday = plan.days[0];
        expect(monday.dayName, equals('Pondělí'));
        expect(monday.trainingType, equals(TrainingType.easyRun));
        expect(monday.targetDistanceKm, equals(8.0));

        // Tuesday: Gym / Strength
        final tuesday = plan.days[1];
        expect(tuesday.dayName, equals('Úterý'));
        expect(tuesday.isStrengthDay, isTrue);

        // Wednesday: Structured Intervals
        final wednesday = plan.days[2];
        expect(wednesday.dayName, equals('Středa'));
        expect(wednesday.isIntervalDay, isTrue);
        expect(wednesday.structuredWorkout, isNotNull);
        expect(
          wednesday.structuredWorkout!.repeatBlocks.first.repeatCount,
          equals(6),
        );

        // Thursday: Rest
        final thursday = plan.days[3];
        expect(thursday.dayName, equals('Čtvrtek'));
        expect(thursday.isRestDay, isTrue);

        // Friday: Tempo 10 km
        final friday = plan.days[4];
        expect(friday.dayName, equals('Pátek'));
        expect(friday.trainingType, equals(TrainingType.tempoRun));
        expect(friday.targetDistanceKm, equals(10.0));

        // Saturday: Gym
        final saturday = plan.days[5];
        expect(saturday.dayName, equals('Sobota'));
        expect(saturday.isStrengthDay, isTrue);

        // Sunday: Long run 18 km
        final sunday = plan.days[6];
        expect(sunday.dayName, equals('Neděle'));
        expect(sunday.trainingType, equals(TrainingType.longRun));
        expect(sunday.targetDistanceKm, equals(18.0));

        // Total plan metrics
        expect(plan.totalRunningKm, greaterThanOrEqualTo(45.0));
        expect(plan.strengthSessionsCount, equals(2));
        expect(plan.restDaysCount, equals(1));
      },
    );
  });

  group('MODUL 3: Watch Sync & Export Bridge', () {
    const bridge = WatchExportBridge();
    final planParser = TrainingPlanParser();

    final intervalWorkout = planParser.parseStructuredIntervals(
      'Rozklus 2 km + 6x 1000m v tempu 3:55/km s meziklusem 90s + výklus 2 km',
    )!;

    test('generates valid Garmin / Coros binary .FIT file bytes', () {
      final fitBytes = bridge.generateFitWorkoutBytes(intervalWorkout);

      expect(fitBytes, isNotEmpty);
      expect(
        fitBytes.length,
        greaterThan(14),
      ); // FIT header size is at least 14 bytes

      // Check FIT file header signature ".FIT" at byte offset 8..11
      final fitSignature = String.fromCharCodes(fitBytes.sublist(8, 12));
      expect(fitSignature, equals('.FIT'));
    });

    test(
      'generates Apple Watch WorkoutKit format payload matching watchOS schema',
      () {
        final payload = bridge.generateAppleWorkoutKitPayload(intervalWorkout);

        expect(payload['activityType'], equals('running'));
        expect(payload['location'], equals('outdoor'));
        expect(payload['displayName'], isNotEmpty);

        final blocks = payload['workoutBlocks'] as List<dynamic>;
        expect(
          blocks.length,
          equals(3),
        ); // warmUp, work (6 iterations), coolDown

        // Warmup block
        expect(blocks[0]['purpose'], equals('warmUp'));
        expect(blocks[0]['step']['goal']['type'], equals('distance'));
        expect(blocks[0]['step']['goal']['value'], equals(2000.0));

        // Interval repeat block
        expect(blocks[1]['purpose'], equals('work'));
        expect(blocks[1]['iterations'], equals(6));
        final steps = blocks[1]['steps'] as List<dynamic>;
        expect(steps.length, equals(2));
        expect(steps[0]['goal']['value'], equals(1000.0));
        expect(steps[0]['alert']['type'], equals('pace'));

        // Cooldown block
        expect(blocks[2]['purpose'], equals('coolDown'));
        expect(blocks[2]['step']['goal']['value'], equals(2000.0));
      },
    );
  });

  group(
    'MODUL 4: Custom Plan Ingestion, Normalization, Multi-week & Calendar Bridge',
    () {
      final parser = TrainingPlanParser();

      test(
        'OcrTextNormalizer cleans common OCR artifacts in coach schedules',
        () {
          const noisyText = '''
Po: l0 km volně @ 4.15/km
St: 6x 1OOOm v tempu 3.55/km s meziklusem 1:30
Pá: 1O km tempo
''';

          final normalized = OcrTextNormalizer.normalize(noisyText);

          expect(normalized, contains('10 km'));
          expect(normalized, contains('4:15/km'));
          expect(normalized, contains('6x 1000m'));
          expect(normalized, contains('3:55/km'));
          expect(normalized, contains('90s'));
        },
      );

      test('parses schedule without Czech diacritics (Ut, Ct, Pa)', () {
        const scheduleNoDiacritics = '''
Po: 10 km volny beh
Ut: Posilovna vrsek
St: 8x 400m v tempu 3:30/km meziklus 60s
Ct: Volno
Pa: 12 km tempo 4:10/km
So: Posilka nohy
Ne: 20 km dlouhy beh
''';

        final plan = parser.parse(scheduleNoDiacritics);

        expect(plan.days.length, equals(7));
        expect(plan.days[0].dayName, equals('Pondělí'));
        expect(plan.days[1].dayName, equals('Úterý'));
        expect(plan.days[1].isStrengthDay, isTrue);
        expect(plan.days[2].dayName, equals('Středa'));
        expect(plan.days[2].isIntervalDay, isTrue);
        expect(plan.days[3].dayName, equals('Čtvrtek'));
        expect(plan.days[3].isRestDay, isTrue);
        expect(plan.days[4].dayName, equals('Pátek'));
        expect(plan.days[4].trainingType, equals(TrainingType.tempoRun));
        expect(plan.days[5].dayName, equals('Sobota'));
        expect(plan.days[5].isStrengthDay, isTrue);
        expect(plan.days[6].dayName, equals('Neděle'));
        expect(plan.days[6].trainingType, equals(TrainingType.longRun));
      });

      test('parses numbered days format (Den 1 to Den 7)', () {
        const numberedDays = '''
Den 1: 8 km volný běh
Den 2: Posilovna core
Den 3: 5x 1000m tempo 3:50/km meziklus 90s
Den 4: Volný den
Den 5: 10 km tempo 4:15
Den 6: Regenerace a mobilita
Den 7: Dlouhý běh 16 km
''';

        final plan = parser.parse(numberedDays);

        expect(plan.days.length, equals(7));
        expect(plan.days[0].dayName, equals('Pondělí'));
        expect(plan.days[0].targetDistanceKm, equals(8.0));
        expect(plan.days[1].isStrengthDay, isTrue);
        expect(plan.days[2].isIntervalDay, isTrue);
        expect(plan.days[3].isRestDay, isTrue);
        expect(plan.days[5].trainingType, equals(TrainingType.recovery));
        expect(plan.days[6].targetDistanceKm, equals(16.0));
      });

      test(
        'parses multi-week schedule into sequential calendar weeks without day collisions',
        () {
          const twoWeekSchedule = '''
Týden 1:
Po: 8 km volně
Út: Posilovna
St: 6x 1000m tempo 3:55 pauza 90s
Čt: Volno
Pá: 10 km tempo
So: Volno
Ne: 15 km long run

Týden 2:
Po: 10 km volně
Út: Posilovna
St: 8x 1000m tempo 3:50 pauza 90s
Čt: Volno
Pá: 12 km tempo
So: Volno
Ne: 18 km long run
''';

          final startDate = DateTime(2026, 11, 2); // Monday Nov 2, 2026
          final plan = parser.parse(twoWeekSchedule, startDate: startDate);

          expect(plan.days.length, equals(14));

          // Week 1 days
          expect(
            plan.days[0].date,
            equals(DateTime(2026, 11, 2)),
          ); // Week 1 Monday
          expect(
            plan.days[6].date,
            equals(DateTime(2026, 11, 8)),
          ); // Week 1 Sunday

          // Week 2 days
          expect(
            plan.days[7].date,
            equals(DateTime(2026, 11, 9)),
          ); // Week 2 Monday
          expect(
            plan.days[13].date,
            equals(DateTime(2026, 11, 15)),
          ); // Week 2 Sunday

          // Total running km should reflect both weeks
          expect(plan.totalRunningKm, greaterThan(70.0));

          // Bridge to WeeklyPlans
          final weeklyPlans = plan.toWeeklyPlans();
          expect(weeklyPlans.length, equals(2));
          expect(weeklyPlans[0].workouts.length, equals(7));
          expect(weeklyPlans[1].workouts.length, equals(7));
          expect(weeklyPlans[0].weekStartDate, equals(DateTime(2026, 11, 2)));
          expect(weeklyPlans[1].weekStartDate, equals(DateTime(2026, 11, 9)));
        },
      );

      test(
        'correctly detects race days, cross-training, duration-based runs, and meter distances',
        () {
          const variedSchedule = '''
Po: 10 000 m volný běh
Út: Kolo 40 km vytrvalost
St: 5000m regenerační výklus
Čt: Běh 45 minut volně
Pá: Volno
So: Závod 10 km
Ne: 90 min dlouhý běh
''';

          final plan = parser.parse(variedSchedule);

          expect(plan.days.length, equals(7));

          // Monday: 10 000 m -> 10.0 km
          expect(plan.days[0].targetDistanceKm, equals(10.0));

          // Tuesday: Kolo -> Cross-training
          expect(plan.days[1].trainingType, equals(TrainingType.crossTraining));
          expect(plan.days[1].targetDistanceKm, equals(40.0));

          // Wednesday: 5000m recovery
          expect(plan.days[2].targetDistanceKm, equals(5.0));

          // Thursday: 45 min duration
          expect(plan.days[3].targetDurationMinutes, equals(45));

          // Saturday: Závod 10 km -> Race
          expect(plan.days[5].trainingType, equals(TrainingType.race));
          expect(plan.days[5].targetDistanceKm, equals(10.0));

          // Sunday: 90 min long run
          expect(plan.days[6].trainingType, equals(TrainingType.longRun));
          expect(plan.days[6].targetDurationMinutes, equals(90));
        },
      );
    },
  );
}
