import 'package:athletics_app/models/training_plan.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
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

  test(
    'moveWorkoutToDay, swapWorkoutDays, and skipWorkout return false when plan is absent',
    () async {
      final service = TrainingPlanService();
      expect(
        await service.moveWorkoutToDay(
          planId: 'missing',
          workoutId: 'w1',
          targetDay: WeekDay.friday,
        ),
        isFalse,
      );
      expect(
        await service.swapWorkoutDays(
          planId: 'missing',
          firstWorkoutId: 'w1',
          secondWorkoutId: 'w2',
        ),
        isFalse,
      );
      expect(
        await service.skipWorkout(
          planId: 'missing',
          workoutId: 'w1',
          reason: 'travel',
        ),
        isFalse,
      );
    },
  );

  test(
    'moveWorkoutToDay, swapWorkoutDays, and skipWorkout refuse completed workouts',
    () async {
      final service = TrainingPlanService();
      final plan = WeeklyPlan(
        id: 'plan_completed_guard',
        name: 'Guard Test Week',
        weekStartDate: DateTime(2026, 4, 6),
        totalPlannedDistance: 30.0,
        totalPlannedDuration: const Duration(hours: 3),
        workouts: [
          PlannedWorkout(
            id: 'w_done',
            day: WeekDay.monday,
            type: TrainingType.tempoRun,
            title: 'Tempo Run',
            isCompleted: true,
          ),
          PlannedWorkout(
            id: 'w_open_a',
            day: WeekDay.wednesday,
            type: TrainingType.easyRun,
            title: 'Easy Run',
          ),
          PlannedWorkout(
            id: 'w_open_b',
            day: WeekDay.friday,
            type: TrainingType.longRun,
            title: 'Long Run',
          ),
        ],
      );
      await service.saveWeeklyPlan(plan);

      expect(
        await service.moveWorkoutToDay(
          planId: plan.id,
          workoutId: 'w_done',
          targetDay: WeekDay.tuesday,
        ),
        isFalse,
      );
      expect(
        await service.skipWorkout(
          planId: plan.id,
          workoutId: 'w_done',
          reason: 'tired',
        ),
        isFalse,
      );
      expect(
        await service.swapWorkoutDays(
          planId: plan.id,
          firstWorkoutId: 'w_done',
          secondWorkoutId: 'w_open_a',
        ),
        isFalse,
      );
      expect(
        await service.swapWorkoutDays(
          planId: plan.id,
          firstWorkoutId: 'w_open_a',
          secondWorkoutId: 'w_done',
        ),
        isFalse,
      );

      final afterRefusals = await service.getWeeklyPlanById(plan.id);
      final doneWorkout = afterRefusals!.workouts.firstWhere(
        (w) => w.id == 'w_done',
      );
      expect(doneWorkout.isCompleted, isTrue);
      expect(doneWorkout.type, TrainingType.tempoRun);
      expect(doneWorkout.day, WeekDay.monday);

      // Uncompleted workouts can be swapped, moved, and skipped.
      expect(
        await service.swapWorkoutDays(
          planId: plan.id,
          firstWorkoutId: 'w_open_a',
          secondWorkoutId: 'w_open_b',
        ),
        isTrue,
      );
      final afterSwap = await service.getWeeklyPlanById(plan.id);
      expect(
        afterSwap!.workouts.firstWhere((w) => w.id == 'w_open_a').day,
        WeekDay.friday,
      );
      expect(
        afterSwap.workouts.firstWhere((w) => w.id == 'w_open_b').day,
        WeekDay.wednesday,
      );

      expect(
        await service.moveWorkoutToDay(
          planId: plan.id,
          workoutId: 'w_open_a',
          targetDay: WeekDay.saturday,
        ),
        isTrue,
      );
      expect(
        await service.skipWorkout(
          planId: plan.id,
          workoutId: 'w_open_b',
          reason: 'travel',
        ),
        isTrue,
      );
      final finalPlan = await service.getWeeklyPlanById(plan.id);
      expect(
        finalPlan!.workouts.firstWhere((w) => w.id == 'w_open_a').day,
        WeekDay.saturday,
      );
      final skipped = finalPlan.workouts.firstWhere((w) => w.id == 'w_open_b');
      expect(skipped.type, TrainingType.rest);
      expect(skipped.isCompleted, isFalse);
      expect(skipped.description, 'Skipped (Long Run): travel');
    },
  );
}
