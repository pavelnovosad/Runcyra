import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fit_tool/fit_tool.dart';
import 'package:athletics_app/services/audio/ai_pace_audio_coach_service.dart';
import 'package:athletics_app/services/garmin/garmin_fit_encoder.dart';
import 'package:athletics_app/services/sync/wearable_workout_sync_service.dart';
import 'package:athletics_app/services/training/quick_plan_generator_service.dart';
import 'package:athletics_app/services/training/rehab_plan_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const ttsChannel = MethodChannel('flutter_tts');

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ttsChannel, (call) async => 1);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ttsChannel, null);
  });

  group('PILÍŘ 1: Watch Workout Export & Audio Coach', () {
    test(
      'Garmin FIT encoder creates structured interval tree with Warmup, Repeats, and Cooldown',
      () {
        final syncService = WearableWorkoutSyncService.instance;

        // 5x 1000m @ 4:10/km (250 s/km) with 90s recovery
        final workout = syncService.createRunnaIntervalWorkout(
          title: '5x 1000m VO2max Runna',
          reps: 5,
          workDistanceMeters: 1000,
          targetPaceSecondsPerKm: 250.0, // 4:10 /km
          recoverySeconds: 90,
          warmupDistanceMeters: 1500,
          cooldownDistanceMeters: 1200,
          paceToleranceSeconds: 6.0,
        );

        expect(workout.steps.length, equals(4));
        expect(workout.steps[0].stepType, equals(WorkoutStepType.warmup));
        expect(workout.steps[0].distanceMeters, equals(1500));

        expect(workout.steps[1].stepType, equals(WorkoutStepType.interval));
        expect(workout.steps[1].distanceMeters, equals(1000));
        expect(workout.steps[1].repeatCount, equals(5));
        // Target pace ±6 s/km: 244s to 256s
        expect(workout.steps[1].targetLow, equals(244.0));
        expect(workout.steps[1].targetHigh, equals(256.0));

        expect(workout.steps[2].stepType, equals(WorkoutStepType.recovery));
        expect(workout.steps[2].durationSeconds, equals(90));
        expect(workout.steps[2].repeatCount, equals(5));

        expect(workout.steps[3].stepType, equals(WorkoutStepType.cooldown));
        expect(workout.steps[3].distanceMeters, equals(1200));

        // Test binary FIT encoding with unrolled steps
        final unrolledBytes = GarminFitEncoder.encode(
          workout,
          unrollRepeats: true,
        );
        expect(unrolledBytes, isNotEmpty);
        expect(unrolledBytes.length, greaterThan(14));

        // FIT file signature header check
        final sig = String.fromCharCodes(unrolledBytes.sublist(8, 12));
        expect(sig, equals('.FIT'));

        final decodedUnrolled = FitFile.fromBytes(
          Uint8List.fromList(unrolledBytes),
        );
        expect(decodedUnrolled.header.recordsSize, greaterThan(0));

        // Test binary FIT encoding with native repeat loop
        final nativeBytes = GarminFitEncoder.encode(
          workout,
          unrollRepeats: false,
        );
        expect(nativeBytes, isNotEmpty);
        final decodedNative = FitFile.fromBytes(
          Uint8List.fromList(nativeBytes),
        );
        expect(decodedNative.header.recordsSize, greaterThan(0));
      },
    );

    test(
      'AiPaceAudioCoachService audio ducking lifecycle and voice cue formatting',
      () async {
        final coach = AiPaceAudioCoachService.instance;
        coach.setLanguage('cs');

        // Test 1: Start Countdown
        // "Připrav se, za 3, 2, 1... zrychlujeme! 1 kilometr v tempu 4:10."
        final startCue = coach.formatIntervalStartCountdown(
          repIndex: 1,
          totalReps: 5,
          distanceMeters: 1000,
          targetPaceSecondsPerKm: 250.0, // 4:10/km
        );
        expect(
          startCue,
          contains(
            'Připrav se, za 3, 2, 1... zrychlujeme! 1 kilometr v tempu 4:10.',
          ),
        );

        // Test 2: Mid-interval milestone
        // "Máš za sebou 500 metrů, tempo držíš skvěle."
        final midCue = coach.formatMidIntervalCue(
          completedDistanceMeters: 500,
          currentPaceSecondsPerKm: 250.0,
          targetPaceSecondsPerKm: 250.0,
        );
        expect(midCue, equals('Máš za sebou 500 metrů, tempo držíš skvěle.'));

        // Test 3: Interval End Recovery
        // "Cíl úseku! Teď 90 sekund lehký meziklus."
        final endCue = coach.formatIntervalEndCue(recoveryDurationSeconds: 90);
        expect(endCue, equals('Cíl úseku! Teď 90 sekund lehký meziklus.'));

        // Test 4: Audio Ducking toggle
        expect(coach.isAudioDuckingActive, isFalse);
        coach.duckBackgroundMusic();
        expect(coach.isAudioDuckingActive, isTrue);
        coach.restoreBackgroundMusic();
        expect(coach.isAudioDuckingActive, isFalse);
      },
    );
  });

  group('PILÍŘ 2: Quick Plan Generator Service (4 Questions in 60s)', () {
    test('Calculates 6 scientific training paces based on 24:30 5k time', () {
      final service = QuickPlanGeneratorService.instance;

      // 24:30 = 1470 seconds (4:54/km)
      final paces = service.calculate6TrainingPaces(
        current5kTimeSeconds: 1470.0,
        restingHr: 55,
        maxHr: 190,
      );

      expect(paces.estimatedVo2Max, greaterThan(35.0));
      expect(paces.estimatedVo2Max, lessThan(60.0));

      // 5k pace = 294 s/km (4:54)
      // 1. Easy: ~ 5k + 80s (374 s/km = 6:14/km)
      expect(paces.easy.paceSecondsPerKm, closeTo(374.0, 5.0));
      // 2. Long: ~ 5k + 65s (359 s/km = 5:59/km)
      expect(paces.longRun.paceSecondsPerKm, closeTo(359.0, 5.0));
      // 3. Marathon: ~ 5k + 40s (334 s/km = 5:34/km)
      expect(paces.marathon.paceSecondsPerKm, closeTo(334.0, 5.0));
      // 4. Tempo: ~ 5k + 18s (312 s/km = 5:12/km)
      expect(paces.tempo.paceSecondsPerKm, closeTo(312.0, 5.0));
      // 5. Intervals: ~ 5k pace (294 s/km = 4:54/km)
      expect(paces.intervals.paceSecondsPerKm, closeTo(294.0, 2.0));
      // 6. Sprints: ~ 5k - 24s (270 s/km = 4:30/km)
      expect(paces.sprints.paceSecondsPerKm, closeTo(270.0, 5.0));

      expect(paces.allZones.length, equals(6));
    });

    test(
      'Generates 12-week 10k plan with Base, Build, Peak, Taper and Deload every 4th week',
      () async {
        final service = QuickPlanGeneratorService.instance;

        final summary = await service.generateAndSavePlan(
          goal: QuickPlanGoal.tenK,
          totalWeeks: 12,
          daysPerWeek: 4,
          current5kTimeSeconds: 1470.0,
          startDate: DateTime(2026, 11, 2),
        );

        expect(summary.totalWeeks, equals(12));
        expect(summary.daysPerWeek, equals(4));
        expect(summary.weeks.length, equals(12));

        // Check phase distribution: Base -> Build -> Peak -> Taper
        expect(summary.weeks[0].phase, equals(PlanTrainingPhase.base));
        expect(summary.weeks[5].phase, equals(PlanTrainingPhase.build));
        expect(summary.weeks[9].phase, equals(PlanTrainingPhase.peak));
        expect(summary.weeks[11].phase, equals(PlanTrainingPhase.taper));

        // Check Deload week: every 4th week (Week 4, Week 8)
        expect(summary.weeks[3].isDeloadWeek, isTrue); // Week 4
        expect(summary.weeks[7].isDeloadWeek, isTrue); // Week 8

        // Week 4 volume should be less than week 3 due to -25% deload
        expect(
          summary.weeks[3].targetVolumeKm,
          lessThan(summary.weeks[2].targetVolumeKm),
        );
      },
    );

    test('Uses calibrated startingWeeklyKm for Week 1 target volume', () async {
      final service = QuickPlanGeneratorService.instance;

      final summary = await service.generateAndSavePlan(
        goal: QuickPlanGoal.tenK,
        totalWeeks: 8,
        daysPerWeek: 4,
        current5kTimeSeconds: 1200.0,
        startingWeeklyKm: 52.0,
        startDate: DateTime(2026, 11, 2),
      );

      expect(summary.weeks.first.targetVolumeKm, closeTo(52.0, 0.2));
    });
  });

  group('PILÍŘ 3: Rehabilitation & Return to Running Program', () {
    test('Run-Walk interval structured workout generation', () {
      final rehabService = RehabPlanService.instance;

      final workoutPhase1 = rehabService.buildRehabWearableWorkout(
        injuryType: RunningInjuryType.runnersKnee,
        phase: RehabPhase.phase1,
      );

      // Phase 1 has 1 min jog / 1 min walk (10 reps)
      expect(workoutPhase1.steps.length, equals(4));
      expect(
        workoutPhase1.steps[0].stepType,
        equals(WorkoutStepType.warmup),
      ); // 3 min walk
      expect(
        workoutPhase1.steps[1].stepType,
        equals(WorkoutStepType.interval),
      ); // 60s jog
      expect(workoutPhase1.steps[1].durationSeconds, equals(60));
      expect(workoutPhase1.steps[1].repeatCount, equals(10));
      expect(
        workoutPhase1.steps[2].stepType,
        equals(WorkoutStepType.recovery),
      ); // 60s walk
      expect(workoutPhase1.steps[2].durationSeconds, equals(60));
      expect(workoutPhase1.steps[2].repeatCount, equals(10));
      expect(
        workoutPhase1.steps[3].stepType,
        equals(WorkoutStepType.cooldown),
      ); // 3 min walk
    });

    test('Strict ACWR safety rule: max +8% weekly volume increase', () {
      final rehabService = RehabPlanService.instance;

      final previousKm = 10.0;
      final maxSafeKm = rehabService.calculateMaxSafeVolumeKm(previousKm);

      // 10.0 * 1.08 = 10.8 km max (+8%)
      expect(maxSafeKm, equals(10.8));
    });

    test('Pre-run Pain Check clinical scoring logic', () {
      final rehabService = RehabPlanService.instance;

      // Pain 0: Cleared
      final res0 = rehabService.evaluatePainCheck(0);
      expect(res0.isClearedToRun, isTrue);
      expect(res0.action, equals(RehabPainAction.run));

      // Pain 2: Cleared with caution
      final res2 = rehabService.evaluatePainCheck(2);
      expect(res2.isClearedToRun, isTrue);
      expect(res2.action, equals(RehabPainAction.run));

      // Pain 4: NOT cleared -> gentle stretching recommended
      final res4 = rehabService.evaluatePainCheck(4);
      expect(res4.isClearedToRun, isFalse);
      expect(res4.action, equals(RehabPainAction.gentleStretching));

      // Pain 7: NOT cleared -> full rest
      final res7 = rehabService.evaluatePainCheck(7);
      expect(res7.isClearedToRun, isFalse);
      expect(res7.action, equals(RehabPainAction.rest));
    });
  });
}
