import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/training/exercise_models.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/nutrition/race_fueling_service.dart';
import 'package:athletics_app/services/training/gym_workout_service.dart';
import 'package:athletics_app/services/training/training_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    TrainingService.clearCache();
  });

  group('Unified Running + Strength Muscle Fatigue', () {
    test(
      'running session distance, hills, and intensity populate lower-body fatigue with 72h decay',
      () async {
        final now = DateTime(2026, 12, 11, 18, 0);

        final recentHillTempo = TrainingSession(
          id: 'run_recent',
          dateTime: now.subtract(const Duration(hours: 6)),
          distance: 15.0,
          duration: const Duration(minutes: 68),
          heartRateZone: 4,
          paceZone: 4,
          perceivedExertion: 8,
          elevationGain: 320.0,
          activityType: ActivityType.trailRunning,
          trainingTag: 'hills_tempo',
        );

        final expiredRun = TrainingSession(
          id: 'run_old',
          dateTime: now.subtract(const Duration(hours: 80)),
          distance: 25.0,
          duration: const Duration(minutes: 120),
          heartRateZone: 3,
          paceZone: 3,
          perceivedExertion: 7,
          activityType: ActivityType.running,
        );

        final snapshot = await GymWorkoutService.instance.computeMuscleFatigue(
          now: now,
          runningSessions: [recentHillTempo, expiredRun],
        );

        expect(
          snapshot.fatigueByMuscle[MuscleGroup.quadriceps],
          greaterThan(0.5),
        );
        expect(snapshot.fatigueByMuscle[MuscleGroup.calves], greaterThan(0.6));
        expect(
          snapshot.fatigueByMuscle[MuscleGroup.hamstrings],
          greaterThan(0.4),
        );
        expect(snapshot.fatigueByMuscle[MuscleGroup.glutes], greaterThan(0.4));
        expect(snapshot.lowerBodyFatigueIndex, greaterThan(0.5));
        expect(snapshot.advisoryCzech, contains('běh'));

        final staleOnly = await GymWorkoutService.instance.computeMuscleFatigue(
          now: now,
          runningSessions: [expiredRun],
        );
        expect(staleOnly.lowerBodyFatigueIndex, equals(0.0));
        expect(staleOnly.fatigueByMuscle, isEmpty);
      },
    );

    test(
      'running fatigue combines additively with recent gym workout fatigue',
      () async {
        final now = DateTime(2026, 12, 11, 18, 0);

        final gymWorkout = ScannedGymWorkout(
          id: 'gym_1',
          title: 'Leg Strength',
          timestamp: now.subtract(const Duration(hours: 12)),
          exercises: const [
            ExerciseItem(
              id: 'sq_1',
              name: 'Barbell Squat',
              primaryMuscle: MuscleGroup.quadriceps,
              secondaryMuscles: [MuscleGroup.glutes],
              sets: [
                WorkoutSet(setNumber: 1, reps: 8, weight: 80, rpe: 8.0),
                WorkoutSet(setNumber: 2, reps: 8, weight: 80, rpe: 8.5),
                WorkoutSet(setNumber: 3, reps: 8, weight: 80, rpe: 8.5),
              ],
            ),
          ],
        );
        await GymWorkoutService.instance.finishAndSaveWorkout(
          gymWorkout,
          duration: const Duration(minutes: 40),
        );

        final gymOnly = await GymWorkoutService.instance.computeMuscleFatigue(
          now: now,
          runningSessions: const [],
        );

        final easyRun = TrainingSession(
          id: 'run_easy',
          dateTime: now.subtract(const Duration(hours: 2)),
          distance: 10.0,
          duration: const Duration(minutes: 52),
          heartRateZone: 2,
          paceZone: 2,
          perceivedExertion: 5,
          activityType: ActivityType.running,
        );

        final combined = await GymWorkoutService.instance.computeMuscleFatigue(
          now: now,
          runningSessions: [easyRun],
        );

        expect(
          combined.fatigueByMuscle[MuscleGroup.calves]!,
          greaterThan(gymOnly.fatigueByMuscle[MuscleGroup.calves] ?? 0.0),
        );
        expect(
          combined.lowerBodyFatigueIndex,
          greaterThan(gymOnly.lowerBodyFatigueIndex),
        );
        expect(combined.advisoryCzech, contains('běhu i posilovny'));
      },
    );
  });

  group('RaceFuelingService.computeDailyFuelingAdjustment', () {
    test('returns zero adjustment when no sessions logged today', () {
      final adj = RaceFuelingService.instance.computeDailyFuelingAdjustment(
        todaySessions: const [],
      );
      expect(adj.hasTrainingLoad, isFalse);
      expect(adj.extraCarbsGrams, equals(0.0));
      expect(adj.extraFluidMl, equals(0.0));
    });

    test(
      'calculates extra carbs, fluids, and sodium for hard running session',
      () {
        final hardRun = TrainingSession(
          id: 'run_hard',
          dateTime: DateTime(2026, 12, 11, 8, 0),
          distance: 16.0,
          duration: const Duration(minutes: 75),
          heartRateZone: 4,
          paceZone: 4,
          perceivedExertion: 8,
          activityType: ActivityType.running,
        );

        final adj = RaceFuelingService.instance.computeDailyFuelingAdjustment(
          todaySessions: [hardRun],
          bodyWeightKg: 70.0,
        );

        expect(adj.hasTrainingLoad, isTrue);
        expect(adj.extraCarbsGrams, greaterThanOrEqualTo(75.0));
        expect(adj.extraFluidMl, greaterThanOrEqualTo(700.0));
        expect(adj.extraSodiumMg, greaterThanOrEqualTo(500.0));
        expect(adj.recommendationCzech, contains('sacharid'));
      },
    );
  });
}
