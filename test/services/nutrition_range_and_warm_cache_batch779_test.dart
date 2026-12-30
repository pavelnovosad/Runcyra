import 'dart:convert';

import 'package:athletics_app/models/nutrition_models.dart';
import 'package:athletics_app/services/nutrition/nutrition_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

FoodEntry _meal(String id, DateTime ts, {double protein = 40}) => FoodEntry(
  id: id,
  food: Food(
    id: 'food_$id',
    name: 'Meal $id',
    calories: 500,
    protein: protein,
    carbs: 60,
    fat: 12,
  ),
  amount: 100,
  timestamp: ts,
  mealType: MealType.lunch,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SecureStorageService.instance.init();
    await SecureStorageService.instance.clear();
    NutritionService.clearCache();
  });

  group('Batch 779B Nutrition range queries & zero-disk warm cache', () {
    test(
      'range query reads only intersecting monthly shards and warm cache does 0 disk reads',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final service = NutritionService(prefs);
        final storage = SecureStorageService.instance;

        // Seed 6 monthly shards directly in nutritionHistory
        for (var m = 1; m <= 6; m++) {
          final key = 'meals_2026-${m.toString().padLeft(2, '0')}';
          final payload = jsonEncode([
            _meal('m_$m', DateTime(2026, m, 15)).toJson(),
          ]);
          await storage.domainPut(
            SecureStorageDomain.nutritionHistory,
            key,
            payload,
          );
        }

        NutritionService.clearCache();
        NutritionService.debugDiskShardReadCount = 0;

        final range = await service.getMealEntries(
          start: DateTime(2026, 2, 10),
          end: DateTime(2026, 3, 20),
        );
        expect(range.map((e) => e.id).toList(), ['m_2', 'm_3']);
        expect(NutritionService.debugDiskShardReadCount, 2);

        // Second read must hit warm in-memory cache with 0 disk reads
        final warmRange = await service.getMealEntries(
          start: DateTime(2026, 2, 10),
          end: DateTime(2026, 3, 20),
        );
        expect(warmRange.map((e) => e.id).toList(), ['m_2', 'm_3']);
        expect(NutritionService.debugDiskShardReadCount, 2);

        // External domain mutation must invalidate cache immediately
        final updatedPayload = jsonEncode([
          _meal('m_3_new', DateTime(2026, 3, 18)).toJson(),
        ]);
        await storage.domainPut(
          SecureStorageDomain.nutritionHistory,
          'meals_2026-03',
          updatedPayload,
        );
        final afterMutation = await service.getMealEntries(
          start: DateTime(2026, 3, 1),
          end: DateTime(2026, 3, 31),
        );
        expect(afterMutation.map((e) => e.id).toList(), ['m_3_new']);
        expect(NutritionService.debugDiskShardReadCount, greaterThan(2));
      },
    );

    test(
      'getMealsForProteinStreak stops early once an active streak gap is found',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final service = NutritionService(prefs);
        final storage = SecureStorageService.instance;

        // Seed 6 months ending in 2026-06; streak is alive only on June 19-20 (gap on June 18)
        for (var m = 1; m <= 5; m++) {
          final key = 'meals_2026-${m.toString().padLeft(2, '0')}';
          await storage.domainPut(
            SecureStorageDomain.nutritionHistory,
            key,
            jsonEncode([
              _meal('old_$m', DateTime(2026, m, 10), protein: 160).toJson(),
            ]),
          );
        }
        await storage.domainPut(
          SecureStorageDomain.nutritionHistory,
          'meals_2026-06',
          jsonEncode([
            _meal('jun_19', DateTime(2026, 6, 19, 12), protein: 160).toJson(),
            _meal('jun_20', DateTime(2026, 6, 20, 12), protein: 160).toJson(),
          ]),
        );

        NutritionService.clearCache();
        NutritionService.debugDiskShardReadCount = 0;

        final streakMeals = await service.getMealsForProteinStreak(
          proteinTarget: 150,
          referenceDate: DateTime(2026, 6, 20, 18),
        );
        expect(streakMeals.map((e) => e.id).toSet(), {'jun_19', 'jun_20'});
        expect(NutritionService.debugDiskShardReadCount, 1);
      },
    );
  });
}
