import 'package:athletics_app/models/training_plan.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/live_interval_controller.dart';
import 'package:athletics_app/services/training/training_plan_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    TrainingPlanService.clearCache();
    try {
      await SecureStorageService.instance.init();
      await SecureStorageService.instance.clear();
    } catch (error) {
      debugPrint('SecureStorageService setup skipped in unit test: $error');
    }
  });

  test('fromPlannedWorkout converts structured IntervalSegment list', () {
    final workout = PlannedWorkout(
      id: 'w_1',
      day: WeekDay.tuesday,
      type: TrainingType.intervals,
      title: 'Track 6x800',
      intervals: const [
        IntervalSegment(distance: 0.8, paceSeconds: 225, restSeconds: 120),
        IntervalSegment(distance: 0.8, paceSeconds: 225, restSeconds: 120),
        IntervalSegment(distance: 0.8, paceSeconds: 225, restSeconds: 120),
        IntervalSegment(distance: 0.8, paceSeconds: 225, restSeconds: 120),
        IntervalSegment(distance: 0.8, paceSeconds: 225, restSeconds: 120),
        IntervalSegment(distance: 0.8, paceSeconds: 225, restSeconds: 120),
      ],
    );

    final preset = IntervalWorkoutPreset.fromPlannedWorkout(workout);
    expect(preset, isNotNull);
    expect(preset!.id, 'planned_w_1');
    expect(preset.repetitions, 6);
    expect(preset.workDistanceMeters, 800);
    expect(preset.recoveryDuration, const Duration(seconds: 120));
    expect(preset.targetPaceLabel, '3:45 /km');
  });

  test(
    'fromPlannedWorkout and fromCoachWorkout parse distance and duration text',
    () {
      final planned = PlannedWorkout(
        id: 'w_2',
        day: WeekDay.thursday,
        type: TrainingType.intervals,
        title: 'VO2 Max',
        description: '5×1 km with 2 min jog recovery',
        targetPaceSeconds: 240,
      );
      final plannedPreset = IntervalWorkoutPreset.fromPlannedWorkout(planned);
      expect(plannedPreset, isNotNull);
      expect(plannedPreset!.repetitions, 5);
      expect(plannedPreset.workDistanceMeters, 1000);
      expect(plannedPreset.recoveryDuration, const Duration(minutes: 2));
      expect(plannedPreset.targetPaceLabel, '4:00 /km');

      const coach = CoachWorkout(
        id: 'c_1',
        title: 'Norwegian 4×4',
        sport: 'Running',
        type: TrainingType.intervals,
        duration: Duration(minutes: 45),
        distanceKm: 9.0,
        intensityLabel: 'Z4–Z5',
        strain: CoachStrain.high,
        isKeySession: true,
        objective: 'VO2 max stimulus',
        structure: '4x4 min @ threshold, 3 min easy',
        executionCue: 'Stay smooth',
        fueling: 'Carbs before',
        fallback: 'Easy 30 min',
      );
      final coachPreset = IntervalWorkoutPreset.fromCoachWorkout(coach);
      expect(coachPreset, isNotNull);
      expect(coachPreset!.id, 'coach_c_1');
      expect(coachPreset.repetitions, 4);
      expect(coachPreset.workDuration, const Duration(minutes: 4));
      expect(coachPreset.recoveryDuration, const Duration(minutes: 3));
      expect(coachPreset.targetPaceLabel, 'Z4–Z5');
    },
  );

  test(
    'parse handles sec units, warmup, cooldown, and does not misparse cooldown as recovery',
    () {
      const coach = CoachWorkout(
        id: 'sec_1',
        title: 'Strides 6x30 sec',
        sport: 'Running',
        type: TrainingType.intervals,
        duration: Duration(minutes: 40),
        distanceKm: 7.0,
        intensityLabel: 'Z5',
        strain: CoachStrain.moderate,
        isKeySession: false,
        objective: 'Neuromuscular economy',
        structure: '15 min warm-up; 6x30 sec fast, 10 min cool-down.',
        executionCue: 'Relaxed shoulders',
        fueling: 'Water',
        fallback: 'Easy jog',
      );
      final preset = IntervalWorkoutPreset.fromCoachWorkout(coach);
      expect(preset, isNotNull);
      expect(preset!.repetitions, 6);
      expect(preset.workDuration, const Duration(seconds: 30));
      expect(preset.warmupDuration, const Duration(minutes: 15));
      expect(preset.cooldownDuration, const Duration(minutes: 10));
      // Cool-down (10 min) must NOT be misparsed as per-rep recovery!
      expect(preset.recoveryDuration, const Duration(seconds: 90));
    },
  );

  test('matchesWorkoutId matches exact and coach-prefixed exported IDs', () {
    expect(TrainingPlanService.matchesWorkoutId('w_1', 'w_1'), isTrue);
    expect(
      TrainingPlanService.matchesWorkoutId('coach_1766500000000_c_1', 'c_1'),
      isTrue,
    );
    expect(
      TrainingPlanService.matchesWorkoutId(
        'coach_1766500000000_other_c_1',
        'c_1',
      ),
      isTrue,
    );
    expect(
      TrainingPlanService.matchesWorkoutId('coach_1766500000000_c_2', 'c_1'),
      isFalse,
    );
    expect(TrainingPlanService.matchesWorkoutId('other_c_1', 'c_1'), isFalse);
  });

  test(
    'markWorkoutCompletedById returns false when no plan contains workout',
    () async {
      final linked = await TrainingPlanService().markWorkoutCompletedById(
        workoutId: 'missing_workout',
        actualSessionId: 'session_1',
      );
      expect(linked, isFalse);
    },
  );
}
