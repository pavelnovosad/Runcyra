import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/nutrition_models.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/nutrition/nutrition_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late NutritionService service;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized();
    AwsBackupService.instance.disableSyncForTesting = true;
    NutritionService.clearCache();
    final prefs = await SharedPreferences.getInstance();
    service = NutritionService(prefs);
  });

  tearDown(() {
    NutritionService.cancelPendingCoachRefresh();
    AwsBackupService.instance.cancelTimers();
  });

  FoodEntry makeEntry(
    String id,
    DateTime ts, {
    MealType mealType = MealType.lunch,
    String name = 'Chicken Rice Bowl',
  }) {
    return FoodEntry(
      id: id,
      food: Food(
        id: 'food_$id',
        name: name,
        calories: 550,
        protein: 42,
        carbs: 65,
        fat: 12,
      ),
      amount: 100,
      timestamp: ts,
      mealType: mealType,
    );
  }

  group('NutritionService backfill & repeat (Batch 825)', () {
    test(
      'addHydration honors explicit timestamp and leaves today untouched',
      () async {
        final today = DateTime(2026, 12, 30, 10, 0);
        final yesterday = DateTime(2026, 12, 29, 14, 30);

        await service.addHydration(500, timestamp: yesterday);
        await service.addHydration(250, timestamp: today);
        await service.addHydration(300, timestamp: yesterday);

        final yesterdayEntries = await service.getHydrationEntries(
          date: yesterday,
        );
        final todayEntries = await service.getHydrationEntries(date: today);

        expect(yesterdayEntries, hasLength(2));
        expect(yesterdayEntries.map((e) => e.id).toSet(), hasLength(2));
        expect(
          yesterdayEntries.fold<double>(0, (sum, e) => sum + e.amountMl),
          closeTo(800, 0.01),
        );
        expect(todayEntries, hasLength(1));
        expect(todayEntries.single.amountMl, closeTo(250, 0.01));
      },
    );

    test(
      'copyMealSlotFromPreviousDay copies only matching meal slot onto target date with unique IDs',
      () async {
        final yesterday = DateTime(2026, 12, 29);
        final today = DateTime(2026, 12, 30);

        await service.saveMealEntriesBatch([
          makeEntry(
            'y_breakfast',
            DateTime(2026, 12, 29, 7, 30),
            mealType: MealType.breakfast,
            name: 'Oats',
          ),
          makeEntry(
            'y_lunch_1',
            DateTime(2026, 12, 29, 12, 15),
            mealType: MealType.lunch,
            name: 'Salmon Bowl',
          ),
          makeEntry(
            'y_lunch_2',
            DateTime(2026, 12, 29, 12, 20),
            mealType: MealType.lunch,
            name: 'Apple',
          ),
        ]);

        final copiedCount = await service.copyMealSlotFromPreviousDay(
          today,
          MealType.lunch,
        );
        expect(copiedCount, 2);

        final todayEntries = await service.getMealEntries(date: today);
        expect(todayEntries, hasLength(2));
        expect(todayEntries.map((e) => e.id).toSet(), hasLength(2));
        expect(todayEntries.every((e) => e.mealType == MealType.lunch), isTrue);
        expect(
          todayEntries.map((e) => e.food.name).toSet(),
          equals({'Salmon Bowl', 'Apple'}),
        );

        final yesterdayEntries = await service.getMealEntries(date: yesterday);
        expect(yesterdayEntries, hasLength(3));
      },
    );

    test('duplicateMealEntry creates a distinct copy on target date', () async {
      final source = makeEntry(
        'orig_1',
        DateTime(2026, 12, 29, 18, 0),
        mealType: MealType.dinner,
        name: 'Pasta',
      );
      await service.saveMealEntry(source);

      final copy = await service.duplicateMealEntry(
        source,
        DateTime(2026, 12, 30),
      );
      expect(copy.id, isNot(equals(source.id)));
      expect(copy.timestamp.year, 2026);
      expect(copy.timestamp.month, 12);
      expect(copy.timestamp.day, 30);
      expect(copy.timestamp.hour, 18);
      expect(copy.mealType, MealType.dinner);

      final todayEntries = await service.getMealEntries(
        date: DateTime(2026, 12, 30),
      );
      expect(todayEntries, hasLength(1));
      expect(todayEntries.single.id, copy.id);
    });
  });
}
