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
}
