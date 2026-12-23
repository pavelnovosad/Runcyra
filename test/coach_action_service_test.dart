import 'package:athletics_app/models/training_plan.dart';
import 'package:athletics_app/services/training/coach_action_service.dart';
import 'package:athletics_app/services/training/training_plan_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CoachActionService', () {
    test('adjustPlan trims the next unfinished workout', () async {
      final trainingPlanService = _FakeTrainingPlanService(
        plans: <WeeklyPlan>[_buildPlan()],
      );
      final service = CoachActionService(
        trainingPlanService: trainingPlanService,
      );

      final result = await service.adjustPlan();

      expect(result, isNotNull);
      final updated = trainingPlanService.savedPlans.single.workouts.first;
      expect(updated.plannedDistance, closeTo(9.8, 0.001));
      expect(updated.plannedDuration, const Duration(minutes: 49));
      expect(updated.paceZone, 3);
      expect(updated.hrZone, 3);
      expect(updated.title, contains('Adjusted'));
      expect(updated.description, contains('Coach adjustment: trimmed dose'));
      expect(trainingPlanService.lastCoachReason, 'Coach adjusted plan');
    });

    test('reduceIntensity softens the workout type and zones', () async {
      final trainingPlanService = _FakeTrainingPlanService(
        plans: <WeeklyPlan>[_buildPlan()],
      );
      final service = CoachActionService(
        trainingPlanService: trainingPlanService,
      );

      final result = await service.reduceIntensity();

      expect(result, isNotNull);
      final updated = trainingPlanService.savedPlans.single.workouts.first;
      expect(updated.type, TrainingType.tempoRun);
      expect(updated.paceZone, 3);
      expect(updated.hrZone, 3);
      expect(updated.title, contains('Tempo Run'));
      expect(
        updated.description,
        contains('Coach reduction: intensity was stepped down'),
      );
      expect(
        trainingPlanService.lastCoachReason,
        'Coach reduced workout intensity',
      );
    });

    test('moveWorkout shifts the workout to the next day', () async {
      final trainingPlanService = _FakeTrainingPlanService(
        plans: <WeeklyPlan>[_buildPlan()],
      );
      final service = CoachActionService(
        trainingPlanService: trainingPlanService,
      );

      final result = await service.moveWorkout();

      expect(result, isNotNull);
      final updated = trainingPlanService.savedPlans.single.workouts.first;
      expect(updated.day, WeekDay.wednesday);
      expect(updated.title, contains('Wednesday'));
      expect(updated.description, contains('Coach move: session was shifted'));
      expect(
        trainingPlanService.lastCoachReason,
        'Coach moved workout to Wednesday',
      );
    });

    test('moveWorkout moves a Sunday workout to next week Monday', () async {
      final weekStart = _startOfWeek(DateTime.now());
      final sundayPlan = WeeklyPlan(
        id: 'plan-sun',
        name: 'Current week',
        weekStartDate: weekStart,
        workouts: <PlannedWorkout>[
          PlannedWorkout(
            id: 'workout-sun',
            day: WeekDay.sunday,
            type: TrainingType.longRun,
            title: 'Long run',
            plannedDistance: 18,
            plannedDuration: const Duration(minutes: 95),
          ),
        ],
        totalPlannedDistance: 18,
        totalPlannedDuration: const Duration(minutes: 95),
      );
      final trainingPlanService = _FakeTrainingPlanService(
        plans: <WeeklyPlan>[sundayPlan],
      );
      final service = CoachActionService(
        trainingPlanService: trainingPlanService,
      );

      final result = await service.moveWorkout();

      expect(result, isNotNull);
      expect(result!.planId, 'plan-sun_next');
      final updatedPlans = await trainingPlanService.getAllWeeklyPlans();
      expect(updatedPlans.length, 2);
      final currentUpdated = updatedPlans.firstWhere((p) => p.id == 'plan-sun');
      final nextWeekUpdated = updatedPlans.firstWhere(
        (p) => p.id == 'plan-sun_next',
      );
      expect(currentUpdated.workouts, isEmpty);
      expect(currentUpdated.totalPlannedDistance, 0);
      expect(
        nextWeekUpdated.weekStartDate,
        weekStart.add(const Duration(days: 7)),
      );
      expect(nextWeekUpdated.workouts.single.day, WeekDay.monday);
      expect(nextWeekUpdated.workouts.single.title, contains('Monday'));
      expect(nextWeekUpdated.totalPlannedDistance, 18);
      expect(
        trainingPlanService.lastCoachReason,
        'Coach moved workout to next Monday',
      );
    });

    test('moveWorkout avoids colliding with an occupied next day', () async {
      final weekStart = _startOfWeek(DateTime.now());
      final crowdedPlan = WeeklyPlan(
        id: 'plan-crowded',
        name: 'Crowded week',
        weekStartDate: weekStart,
        workouts: <PlannedWorkout>[
          PlannedWorkout(
            id: 'w-tue',
            day: WeekDay.tuesday,
            type: TrainingType.intervals,
            title: 'Track session',
            plannedDistance: 10,
            plannedDuration: const Duration(minutes: 50),
          ),
          PlannedWorkout(
            id: 'w-wed',
            day: WeekDay.wednesday,
            type: TrainingType.tempoRun,
            title: 'Tempo run',
            plannedDistance: 12,
            plannedDuration: const Duration(minutes: 55),
          ),
        ],
        totalPlannedDistance: 22,
        totalPlannedDuration: const Duration(minutes: 105),
      );
      final trainingPlanService = _FakeTrainingPlanService(
        plans: <WeeklyPlan>[crowdedPlan],
      );
      final service = CoachActionService(
        trainingPlanService: trainingPlanService,
      );

      final result = await service.moveWorkout();

      expect(result, isNotNull);
      final updated = trainingPlanService.savedPlans.single.workouts;
      final days = updated.map((w) => w.day).toSet();
      expect(days.length, updated.length);
      final moved = updated.firstWhere((w) => w.id == 'w-tue');
      expect(moved.day, WeekDay.thursday);
      expect(moved.title, contains('Thursday'));
    });
  });
}

WeeklyPlan _buildPlan() {
  return WeeklyPlan(
    id: 'plan-1',
    name: 'Coach week',
    weekStartDate: _startOfWeek(DateTime.now()),
    workouts: <PlannedWorkout>[
      PlannedWorkout(
        id: 'workout-1',
        day: WeekDay.tuesday,
        type: TrainingType.intervals,
        title: 'Track session',
        plannedDistance: 12,
        plannedDuration: const Duration(minutes: 60),
        paceZone: 4,
        hrZone: 4,
        description: 'Original workout',
      ),
    ],
    totalPlannedDistance: 12,
    totalPlannedDuration: const Duration(minutes: 60),
  );
}

DateTime _startOfWeek(DateTime date) {
  final day = DateTime(date.year, date.month, date.day);
  return day.subtract(Duration(days: day.weekday - 1));
}

class _FakeTrainingPlanService extends TrainingPlanService {
  _FakeTrainingPlanService({required List<WeeklyPlan> plans}) : _plans = plans;

  final List<WeeklyPlan> _plans;
  final List<WeeklyPlan> savedPlans = <WeeklyPlan>[];
  String? lastCoachReason;

  @override
  Future<List<WeeklyPlan>> getAllWeeklyPlans() async =>
      List<WeeklyPlan>.from(_plans);

  @override
  Future<void> saveWeeklyPlan(WeeklyPlan plan, {int? expectedEpoch}) async {
    savedPlans
      ..removeWhere((p) => p.id == plan.id)
      ..add(plan);
    final idx = _plans.indexWhere((p) => p.id == plan.id);
    if (idx >= 0) {
      _plans[idx] = plan;
    } else {
      _plans.add(plan);
    }
  }

  @override
  Future<void> markCoachDataChanged(
    String reason, {
    bool scheduleBackup = true,
    int? expectedEpoch,
  }) async {
    lastCoachReason = reason;
  }
}
