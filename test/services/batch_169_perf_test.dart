import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/training/exercise_models.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/challenges/challenge_hub_service.dart';
import 'package:athletics_app/services/command_deck_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/gym_workout_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CommandDeckService DAG deduplication', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SecureStorageService.instance.setMockInitialized(healthy: true);
      CommandDeckService.clearCache();
    });

    test('build completes cleanly and caches across repeated calls', () async {
      final profile = UserProfile(
        name: 'Runner',
        createdAt: DateTime.utc(2026),
      );
      final service = CommandDeckService();
      final first = await service.build(profile: profile);
      final second = await service.build(profile: profile);
      expect(identical(first, second), isTrue);

      final hub = ChallengeHubService();
      final hubFirst = await hub.build(profile: profile);
      final hubSecond = await hub.build(profile: profile);
      expect(identical(hubFirst, hubSecond), isTrue);
    });
  });

  group('GymWorkoutService cache & historyOverride', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      GymWorkoutService.instance.clearCache();
    });

    test(
      'getWorkoutHistory caches by raw payload and getPreviousSetsForExercise reuses override',
      () async {
        final workout = ScannedGymWorkout(
          id: 'gw_1',
          title: 'Leg Day',
          timestamp: DateTime.utc(2026, 12, 18, 9, 0),
          exercises: [
            ExerciseItem(
              id: 'ex_1',
              name: 'Back Squat',
              primaryMuscle: MuscleGroup.quadriceps,
              sets: [
                WorkoutSet(
                  setNumber: 1,
                  weight: 100,
                  reps: 5,
                  isCompleted: true,
                ),
              ],
            ),
          ],
        );
        SharedPreferences.setMockInitialValues({
          'runcyra_gym_workouts_v1': jsonEncode([workout.toJson()]),
        });

        final first = await GymWorkoutService.instance.getWorkoutHistory();
        expect(first, hasLength(1));
        final second = await GymWorkoutService.instance.getWorkoutHistory();
        expect(second, hasLength(1));
        expect(second.first.id, 'gw_1');

        final prevSets = await GymWorkoutService.instance
            .getPreviousSetsForExercise('Back Squat', historyOverride: first);
        expect(prevSets, hasLength(1));
        expect(prevSets.first.weight, 100);
      },
    );
  });
}
