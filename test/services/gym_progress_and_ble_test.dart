import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/training/exercise_models.dart';
import 'package:athletics_app/screens/wellness/gym_anatomy/realistic_muscle_model_painter.dart';
import 'package:athletics_app/services/sensors/ble_heart_rate_service.dart';
import 'package:athletics_app/services/training/gym_workout_service.dart';
import 'package:athletics_app/services/training/training_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    TrainingService.clearCache();
  });

  test(
    'GymWorkoutService returns chronological e1RM progress and saves routine template',
    () async {
      final now = DateTime.now();
      await GymWorkoutService.instance.finishAndSaveWorkout(
        ScannedGymWorkout(
          id: 'p1',
          title: 'Síla A',
          timestamp: now.subtract(const Duration(days: 7)),
          exercises: const [
            ExerciseItem(
              id: 'sq1',
              name: 'Barbell Squat',
              primaryMuscle: MuscleGroup.quadriceps,
              sets: [WorkoutSet(setNumber: 1, reps: 8, weight: 70)],
            ),
          ],
        ),
        duration: const Duration(minutes: 40),
      );

      final second = ScannedGymWorkout(
        id: 'p2',
        title: 'Síla B',
        timestamp: now,
        exercises: const [
          ExerciseItem(
            id: 'sq2',
            name: 'Barbell Squat',
            primaryMuscle: MuscleGroup.quadriceps,
            sets: [WorkoutSet(setNumber: 1, reps: 8, weight: 80)],
          ),
        ],
      );
      await GymWorkoutService.instance.finishAndSaveWorkout(
        second,
        duration: const Duration(minutes: 42),
      );

      final points = await GymWorkoutService.instance
          .getExerciseProgressHistory('Barbell Squat');
      expect(points.length, equals(2));
      expect(
        points.last.bestEstimated1RM,
        greaterThan(points.first.bestEstimated1RM),
      );

      final savedRoutine = await GymWorkoutService.instance
          .saveWorkoutAsRoutine(second);
      final routines = await GymWorkoutService.instance.getRoutines();
      expect(routines.any((r) => r.id == savedRoutine.id), isTrue);
    },
  );

  test(
    'BleHeartRateService manages connect, live BPM, and disconnect states',
    () async {
      BleHeartRateService.instance.simulateHeartRateForTesting(
        154,
        deviceName: 'Polar H10',
      );
      expect(BleHeartRateService.instance.state.value.isConnected, isTrue);
      expect(
        BleHeartRateService.instance.state.value.heartRateBpm,
        equals(154),
      );
      expect(
        BleHeartRateService.instance.state.value.deviceName,
        equals('Polar H10'),
      );

      await BleHeartRateService.instance.disconnect();
      expect(BleHeartRateService.instance.state.value.isConnected, isFalse);
      expect(BleHeartRateService.instance.state.value.heartRateBpm, isNull);
    },
  );

  test(
    'RealisticMuscleModelPainter paints photorealisticFibers and fatigueHeatmap without error',
    () {
      for (final style in AtlasVisualStyle.values) {
        final painter = RealisticMuscleModelPainter(
          viewSide: MuscleViewSide.anterior,
          selectedMuscleKey: 'quadriceps',
          muscleFatigue: const {'quadriceps': 72.0, 'calves': 45.0},
          workoutLoadLevels: const {'quadriceps': 82.0, 'hamstrings': 55.0},
          visualStyle: style,
        );
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        painter.paint(canvas, const Size(360, 410));
        final picture = recorder.endRecording();
        expect(picture, isNotNull);
      }
    },
  );
}
