import 'dart:convert';

import 'package:athletics_app/models/training/exercise_models.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/gym_workout_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized();
    GymWorkoutService.instance.clearCache();
  });

  group('Batch 182 gym history index & isolate serialization', () {
    test(
      'buildExerciseHistoryIndex returns newest previous sets and max working e1RM',
      () {
        final newer = ScannedGymWorkout(
          id: 'w_new',
          title: 'Leg Day New',
          timestamp: DateTime(2026, 12, 20),
          exercises: const [
            ExerciseItem(
              id: 'e1',
              name: 'Back Squat',
              czechName: 'Zadní dřep',
              primaryMuscle: MuscleGroup.quadriceps,
              sets: [
                WorkoutSet(setNumber: 1, reps: 5, weight: 60, isWarmup: true),
                WorkoutSet(setNumber: 2, reps: 5, weight: 100),
                WorkoutSet(
                  setNumber: 3,
                  reps: 8,
                  weight: 140,
                  isCompleted: false,
                ),
              ],
            ),
          ],
        );

        final older = ScannedGymWorkout(
          id: 'w_old',
          title: 'Leg Day Old',
          timestamp: DateTime(2026, 12, 10),
          exercises: const [
            ExerciseItem(
              id: 'e2',
              name: 'Back Squat',
              czechName: 'Zadní dřep',
              primaryMuscle: MuscleGroup.quadriceps,
              sets: [WorkoutSet(setNumber: 1, reps: 5, weight: 120)],
            ),
          ],
        );

        final index = GymWorkoutService.instance.buildExerciseHistoryIndex([
          newer,
          older,
        ]);

        // Previous sets come from newest workout (sorted newest-first)
        expect(index.previousSetsByKey['back squat']?.length, 3);
        expect(index.previousSetsByKey['zadní dřep']?.length, 3);

        // Best e1RM ignores warmups and incomplete sets, picks 120x5 from older
        final expectedOlder1RM = older.exercises.first.sets.first.estimated1RM;
        expect(
          index.best1RMByKey['back squat'],
          closeTo(expectedOlder1RM, 0.01),
        );
        expect(
          index.best1RMByKey['zadní dřep'],
          closeTo(expectedOlder1RM, 0.01),
        );
      },
    );

    test(
      'getWorkoutHistory decodes large payloads (>=4KB) via isolate and clears on clearLocalData',
      () async {
        final workouts = List<ScannedGymWorkout>.generate(
          22,
          (i) => ScannedGymWorkout(
            id: 'gym_$i',
            title: 'Session $i',
            timestamp: DateTime(2026, 12, 20).subtract(Duration(days: i)),
            exercises: const [
              ExerciseItem(
                id: 'ex_bench',
                name: 'Bench Press',
                czechName: 'Bench press',
                primaryMuscle: MuscleGroup.chest,
                sets: [
                  WorkoutSet(setNumber: 1, reps: 8, weight: 80),
                  WorkoutSet(setNumber: 2, reps: 6, weight: 90),
                ],
              ),
            ],
          ),
        );

        final encoded = jsonEncode(workouts.map((w) => w.toJson()).toList());
        expect(encoded.length, greaterThanOrEqualTo(4096));

        SharedPreferences.setMockInitialValues(<String, Object>{
          'runcyra_gym_workouts_v1': encoded,
        });

        final loaded1 = await GymWorkoutService.instance.getWorkoutHistory();
        expect(loaded1.length, 22);
        expect(loaded1.first.id, 'gym_0');
        expect(loaded1.last.id, 'gym_21');

        final loaded2 = await GymWorkoutService.instance.getWorkoutHistory();
        expect(loaded2.length, 22);

        await AwsBackupService.instance.clearLocalData();
        final afterClear = await GymWorkoutService.instance.getWorkoutHistory();
        expect(afterClear, isEmpty);
      },
    );
  });
}
