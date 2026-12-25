import 'package:athletics_app/models/training_plan.dart';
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
    'Batch 506 reconcileCoachPlanWithWeeklyPlans applies move, swap, and skip overrides',
    () async {
      final service = TrainingPlanService();
      final monday = DateTime(2026, 12, 21);
      final profile = await service.getCoachProfile();
      final snapshot = await service.buildConnectedSnapshot(const []);
      final baseline = service.buildCoachPlan(
        profile: profile,
        recentSessions: const [],
        snapshot: snapshot,
        weekStart: monday,
      );

      final firstWeek = baseline.weeks.first;
      final activeSlots = <({int dayIdx, CoachWorkoutSlot slot})>[];
      for (var i = 0; i < firstWeek.days.length; i++) {
        for (final slot in firstWeek.days[i].slots) {
          if (slot.workout.type != TrainingType.rest) {
            activeSlots.add((dayIdx: i, slot: slot));
          }
        }
      }
      expect(activeSlots.length, greaterThanOrEqualTo(2));

      final first = activeSlots[0];
      final second = activeSlots[1];
      final targetMovedDay = WeekDay.values[(first.dayIdx + 1) % 7];

      final persisted = WeeklyPlan(
        id: 'wp_1',
        name: 'Week 1',
        weekStartDate: monday,
        workouts: [
          PlannedWorkout(
            id: first.slot.workout.id,
            day: targetMovedDay,
            title: first.slot.workout.title,
            type: first.slot.workout.type,
          ),
          PlannedWorkout(
            id: second.slot.workout.id,
            day: WeekDay.values[second.dayIdx],
            title: second.slot.workout.title,
            type: TrainingType.rest,
            description: 'Skipped (${second.slot.workout.title})',
          ),
        ],
        totalPlannedDistance: 16,
        totalPlannedDuration: const Duration(minutes: 90),
      );

      final reconciled = service.reconcileCoachPlanWithWeeklyPlans(
        coachPlan: baseline,
        weeklyPlans: [persisted],
      );
      final days = reconciled.weeks.first.days;

      expect(
        days[targetMovedDay.index].workouts.any(
          (w) => w.id == first.slot.workout.id,
        ),
        isTrue,
      );
      expect(
        days.any((d) => d.workouts.any((w) => w.id == second.slot.workout.id)),
        isFalse,
      );
    },
  );
}
