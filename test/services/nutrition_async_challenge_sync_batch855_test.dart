import 'package:athletics_app/models/nutrition_models.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/nutrition/nutrition_service.dart';
import 'package:athletics_app/services/training/training_service.dart';
import 'package:athletics_app/services/xp_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _CountingTrainingService extends Fake implements TrainingService {
  int getAllCalls = 0;

  @override
  Future<List<TrainingSession>> getAllTrainingSessions({
    bool forceRefresh = false,
  }) async {
    getAllCalls++;
    return const <TrainingSession>[];
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    NutritionService.clearCache();
    XpService.cancelPendingNutritionChallengeSync();
  });

  tearDown(() {
    XpService.cancelPendingNutritionChallengeSync();
  });

  test(
    'updateNutritionChallengesOnly skips training reads and short-circuits when daily cap reached',
    () async {
      final now = DateTime.now();
      final today =
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      SharedPreferences.setMockInitialValues(<String, Object>{
        'challenge_unlock_day': today,
        'challenge_unlock_used': 5,
      });

      final training = _CountingTrainingService();
      final xp = XpService(UserProfileService(), training);
      await xp.updateNutritionChallengesOnly();

      expect(training.getAllCalls, 0);
      expect(NutritionService.debugDiskShardReadCount, 0);
    },
  );

  test(
    'Monthly nutrition summary index updates incrementally without re-reading historical shards',
    () async {
      final prefs = await SharedPreferences.getInstance();
      final service = NutritionService(prefs);

      final jan = DateTime(2026, 1, 10, 12);
      final feb = DateTime(2026, 2, 12, 12);
      await service.saveMealEntry(
        FoodEntry(
          id: 'm1',
          food: Food(
            id: 'f1',
            name: 'Oats',
            calories: 380,
            protein: 14,
            carbs: 65,
            fat: 7,
          ),
          amount: 100,
          timestamp: jan,
          mealType: MealType.breakfast,
        ),
      );
      await service.addHydration(500, timestamp: jan);
      await service.addHydration(250, timestamp: feb);
      await service.addSupplement(
        SupplementRoutineEntry(
          id: 's1',
          name: 'Magnesium',
          dosage: '400 mg',
          timestamp: feb,
          timeOfDay: 'evening',
          isTaken: true,
        ),
      );

      final initial = await service.getNutritionChallengeSummary();
      expect(initial.mealTotalsByDay.length, 1);
      expect(initial.totalHydrationMl, 750);
      expect(initial.supplementTakenDays.length, 1);

      NutritionService.debugDiskShardReadCount = 0;
      await service.addHydration(300, timestamp: feb);
      final updated = await service.getNutritionChallengeSummary();
      expect(updated.totalHydrationMl, 1050);
      expect(NutritionService.debugDiskShardReadCount, 0);
    },
  );
}
