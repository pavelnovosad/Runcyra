import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/training/exercise_models.dart';
import 'package:athletics_app/services/training/gym_workout_service.dart';
import 'package:athletics_app/services/training/training_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    TrainingService.clearCache();
  });

  test('WorkoutSet.estimated1RM computes Epley formula and lbs conversion', () {
    const setKg = WorkoutSet(setNumber: 1, reps: 5, weight: 100);
    expect(setKg.estimated1RM, closeTo(116.67, 0.1));

    const singleRep = WorkoutSet(setNumber: 1, reps: 1, weight: 120);
    expect(singleRep.estimated1RM, equals(120.0));

    const setLbs = WorkoutSet(
      setNumber: 1,
      reps: 10,
      weight: 225,
      weightUnit: 'lbs',
    );
    expect(setLbs.effectiveWeightKg, closeTo(102.058, 0.1));
  });

  test('calculateBarbellPlates returns exact plates per side', () {
    final breakdown = GymWorkoutService.instance.calculateBarbellPlates(105.0);
    // 105 - 20 = 85 -> 42.5 per side = 25 + 15 + 2.5
    expect(breakdown.achievedWeightKg, equals(105.0));
    expect(breakdown.platesPerSide[25.0], equals(1));
    expect(breakdown.platesPerSide[15.0], equals(1));
    expect(breakdown.platesPerSide[2.5], equals(1));
  });

  test(
    'finishAndSaveWorkout persists history, TrainingSession, previous ghost, PRs and fatigue',
    () async {
      final now = DateTime.now();
      final firstWorkout = ScannedGymWorkout(
        id: 'w1',
        title: 'Nohy A',
        timestamp: now.subtract(const Duration(hours: 6)),
        exercises: const [
          ExerciseItem(
            id: 'sq1',
            name: 'Barbell Squat',
            czechName: 'Dřepy s osou',
            primaryMuscle: MuscleGroup.quadriceps,
            secondaryMuscles: [MuscleGroup.glutes, MuscleGroup.hamstrings],
            sets: [
              WorkoutSet(setNumber: 1, reps: 8, weight: 80, rpe: 8.0),
              WorkoutSet(setNumber: 2, reps: 8, weight: 80, rpe: 8.5),
              WorkoutSet(setNumber: 3, reps: 8, weight: 80, rpe: 9.0),
              WorkoutSet(setNumber: 4, reps: 8, weight: 80, rpe: 9.0),
            ],
          ),
        ],
      );

      final res1 = await GymWorkoutService.instance.finishAndSaveWorkout(
        firstWorkout,
        duration: const Duration(minutes: 45),
      );
      expect(res1.newPersonalRecords, isNotEmpty);

      final prevSets = await GymWorkoutService.instance
          .getPreviousSetsForExercise('Barbell Squat');
      expect(prevSets.length, equals(4));
      expect(prevSets.first.weight, equals(80.0));

      final fatigue = await GymWorkoutService.instance.computeMuscleFatigue(
        now: now,
      );
      expect(fatigue.fatigueByMuscle[MuscleGroup.quadriceps], greaterThan(0.4));
      expect(fatigue.lowerBodyFatigueIndex, greaterThan(0.3));

      final secondWorkout = ScannedGymWorkout(
        id: 'w2',
        title: 'Nohy B',
        timestamp: now,
        exercises: const [
          ExerciseItem(
            id: 'sq2',
            name: 'Barbell Squat',
            czechName: 'Dřepy s osou',
            primaryMuscle: MuscleGroup.quadriceps,
            secondaryMuscles: [MuscleGroup.glutes],
            sets: [WorkoutSet(setNumber: 1, reps: 8, weight: 95, rpe: 8.5)],
          ),
        ],
      );

      final res2 = await GymWorkoutService.instance.finishAndSaveWorkout(
        secondWorkout,
        duration: const Duration(minutes: 40),
      );
      expect(
        res2.newPersonalRecords.any((p) => p.contains('Nové 1RM')),
        isTrue,
      );

      final trainingSessions = await TrainingService().getAllTrainingSessions();
      expect(trainingSessions.length, greaterThanOrEqualTo(2));
    },
  );
}
