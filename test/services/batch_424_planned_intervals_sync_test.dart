import 'package:athletics_app/models/training_plan.dart';
import 'package:athletics_app/services/training/live_interval_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'fromCoachWorkout parses tempoRun with structured RxD sets and hyphenated phases',
    () {
      const workout = CoachWorkout(
        id: 'cw_tempo_1',
        title: 'Cruise intervals',
        sport: 'Running',
        type: TrainingType.tempoRun,
        duration: Duration(minutes: 50),
        distanceKm: 10,
        intensityLabel: '4:05 /km',
        strain: CoachStrain.high,
        isKeySession: true,
        objective: 'Threshold',
        structure:
            '8-12 min warm-up, 3x2 km threshold, 2 min jog recovery, 10–14 min cool-down',
        executionCue: 'Stay controlled',
        fueling: 'Carbs before',
        fallback: 'Easy 30 min',
      );
      final preset = IntervalWorkoutPreset.fromCoachWorkout(workout);
      expect(preset, isNotNull);
      expect(preset!.repetitions, 3);
      expect(preset.workDistanceMeters, 2000);
      expect(preset.warmupDuration, const Duration(minutes: 10));
      expect(preset.cooldownDuration, const Duration(minutes: 12));
      expect(preset.recoveryDuration, const Duration(minutes: 2));
    },
  );

  test(
    'fromPlannedWorkout preserves heterogeneous blocks and warmup/cooldown',
    () {
      final workout = PlannedWorkout(
        id: 'pw_mix',
        day: WeekDay.tuesday,
        title: 'Mixed ladder',
        type: TrainingType.intervals,
        description: '10-12 min warm-up, mixed ladder, 6-8 min cool-down',
        intervals: const [
          IntervalSegment(distance: 0.4, paceSeconds: 210, restSeconds: 60),
          IntervalSegment(distance: 0.8, paceSeconds: 225, restSeconds: 90),
          IntervalSegment(distance: 1.2, paceSeconds: 240, restSeconds: 120),
        ],
      );
      final preset = IntervalWorkoutPreset.fromPlannedWorkout(workout);
      expect(preset, isNotNull);
      expect(preset!.repetitions, 3);
      expect(preset.warmupDuration, const Duration(minutes: 11));
      expect(preset.cooldownDuration, const Duration(minutes: 7));
      expect(preset.subtitle, contains('400–1200 m'));
      expect(preset.targetPaceLabel, '3:30–4:00 /km');
    },
  );
}
