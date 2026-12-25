import 'package:athletics_app/models/training_plan.dart';
import 'package:athletics_app/services/training/live_interval_controller.dart';
import 'package:athletics_app/services/training/training_plan_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    TrainingPlanService.clearCache();
  });

  test(
    'LiveIntervalController advances heterogeneous ladder segments at exact per-rep distances and rests',
    () {
      final workout = PlannedWorkout(
        id: 'pw_ladder',
        day: WeekDay.tuesday,
        title: 'Ladder',
        type: TrainingType.intervals,
        intervals: const [
          IntervalSegment(distance: 1.0, paceSeconds: 230, restSeconds: 120),
          IntervalSegment(distance: 0.4, paceSeconds: 210, restSeconds: 60),
        ],
      );
      final preset = IntervalWorkoutPreset.fromPlannedWorkout(workout)!;
      expect(preset.workDistanceMetersForRep(1), 1000);
      expect(preset.workDistanceMetersForRep(2), 400);
      expect(preset.recoveryDurationForRep(1), const Duration(seconds: 120));
      expect(preset.recoveryDurationForRep(2), const Duration(seconds: 60));

      final controller = LiveIntervalController()..selectPreset(preset);
      controller.start();
      // At 750 m (above old averaged 700 m!), rep 1 MUST still be in work.
      expect(
        controller.updateProgress(
          totalDistanceKm: 0.75,
          movingElapsed: const Duration(minutes: 3),
          isPaused: false,
        ),
        isNull,
      );
      expect(controller.phase, IntervalPhase.work);
      expect(controller.currentRepetition, 1);

      // Crossing 1000 m enters recovery with 120s target.
      final toRec = controller.updateProgress(
        totalDistanceKm: 1.0,
        movingElapsed: const Duration(minutes: 4),
        isPaused: false,
      );
      expect(toRec?.newPhase, IntervalPhase.recovery);
      expect(controller.remainingLabel, '02:00');

      // Finishing 120s recovery starts rep 2 (400 m target).
      final toRep2 = controller.updateProgress(
        totalDistanceKm: 1.0,
        movingElapsed: const Duration(minutes: 6),
        isPaused: false,
      );
      expect(toRep2?.newPhase, IntervalPhase.work);
      expect(controller.currentRepetition, 2);
      expect(controller.remainingLabel, '400 m');

      // Crossing 400 m completes the ladder.
      final done = controller.updateProgress(
        totalDistanceKm: 1.4,
        movingElapsed: const Duration(minutes: 7, seconds: 25),
        isPaused: false,
      );
      expect(done?.newPhase, IntervalPhase.completed);
    },
  );

  test('fromCoachWorkout parses multi-block distance ladders in order', () {
    const workout = CoachWorkout(
      id: 'cw_multi',
      title: 'Speed ladder',
      sport: 'Running',
      type: TrainingType.intervals,
      duration: Duration(minutes: 50),
      distanceKm: 10,
      intensityLabel: '3:55 /km',
      strain: CoachStrain.high,
      isKeySession: true,
      objective: 'Speed endurance',
      structure: '2x1km + 4x400m, 90s rest',
      executionCue: 'Stay tall',
      fueling: 'Carbs',
      fallback: 'Easy run',
    );
    final preset = IntervalWorkoutPreset.fromCoachWorkout(workout)!;
    expect(preset.repetitions, 6);
    expect(preset.workDistanceMetersForRep(1), 1000);
    expect(preset.workDistanceMetersForRep(2), 1000);
    expect(preset.workDistanceMetersForRep(3), 400);
    expect(preset.workDistanceMetersForRep(6), 400);
  });

  test(
    'findPlanForWorkoutId respects preferredWeekStart over newer week',
    () async {
      final service = TrainingPlanService();
      final thisMonday = DateTime(2026, 4, 6);
      final nextMonday = DateTime(2026, 4, 13);

      await service.saveWeeklyPlan(
        WeeklyPlan(
          id: 'plan_this',
          name: 'This week',
          weekStartDate: thisMonday,
          workouts: [
            PlannedWorkout(
              id: 'coach_100_tue_key',
              day: WeekDay.tuesday,
              type: TrainingType.intervals,
              title: 'This Tue Intervals',
            ),
          ],
          totalPlannedDistance: 10,
          totalPlannedDuration: const Duration(minutes: 50),
        ),
      );
      await service.saveWeeklyPlan(
        WeeklyPlan(
          id: 'plan_next',
          name: 'Next week',
          weekStartDate: nextMonday,
          workouts: [
            PlannedWorkout(
              id: 'coach_200_tue_key',
              day: WeekDay.tuesday,
              type: TrainingType.intervals,
              title: 'Next Tue Intervals',
            ),
          ],
          totalPlannedDistance: 12,
          totalPlannedDuration: const Duration(minutes: 55),
        ),
      );

      final match = await service.findPlanForWorkoutId(
        'tue_key',
        preferredWeekStart: DateTime(2026, 4, 8),
      );
      expect(match, isNotNull);
      expect(match!.plan.id, 'plan_this');
      expect(match.workout.id, 'coach_100_tue_key');
    },
  );

  test(
    'exportCoachWeek populates PlannedWorkout.intervals for duration-based workouts',
    () async {
      final service = TrainingPlanService();
      final profile = await service.getCoachProfile();
      final monday = DateTime(2026, 4, 20);
      final week = CoachWeek(
        startDate: monday,
        phase: CoachPhase.build,
        theme: 'VO2 Max',
        runningKmTarget: 40,
        cyclingHoursTarget: 0,
        strengthSessionsTarget: 1,
        intensityDistribution: const CoachIntensityDistribution(
          low: 75,
          moderate: 10,
          high: 15,
        ),
        adaptationTargets: const ['VO2 Max'],
        days: [
          CoachDayPlan(
            date: monday.add(const Duration(days: 1)),
            title: 'Key day',
            subtitle: 'Norwegian 4x4',
            strain: CoachStrain.high,
            workouts: const [
              CoachWorkout(
                id: 'cw_4x4',
                title: 'Norwegian 4x4',
                sport: 'Running',
                type: TrainingType.intervals,
                duration: Duration(minutes: 45),
                distanceKm: 9.0,
                intensityLabel: '4:00 /km',
                strain: CoachStrain.high,
                isKeySession: true,
                objective: 'VO2 Max',
                structure: '10 min warm-up, 4x4 min hard, 2 min rest',
                executionCue: 'Even splits',
                fueling: 'Carbs',
                fallback: 'Easy 30 min',
              ),
            ],
            slots: const [],
            checkpoints: const [],
          ),
        ],
      );

      final exported = await service.exportCoachWeek(
        profile: profile,
        coachWeek: week,
      );
      expect(exported.workouts.length, 1);
      final intervals = exported.workouts.first.intervals;
      expect(intervals, isNotNull);
      expect(intervals!.length, 4);
      expect(intervals.first.restSeconds, 120);
      expect(intervals.first.distance, greaterThan(0));
    },
  );
}
