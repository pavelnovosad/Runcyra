import 'package:athletics_app/models/nutrition_models.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/nutrition/nutrition_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => '/tmp/runcyra_batch_437',
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => null,
        );
    AwsBackupService.instance.disableSyncForTesting = true;
    NutritionService.clearCache();
    await SecureStorageService.instance.init();
    await SecureStorageService.instance.clear();
  });

  test(
    'write-through mutations keep typed caches warm without re-decoding',
    () async {
      final prefs = await SharedPreferences.getInstance();
      final service = NutritionService(prefs);

      final food = Food(
        id: 'food_oats',
        name: 'Oats',
        calories: 380,
        protein: 13,
        carbs: 66,
        fat: 7,
      );
      final entry = FoodEntry(
        id: 'entry_1',
        food: food,
        amount: 100,
        mealType: MealType.breakfast,
        timestamp: DateTime(2026, 5, 1, 8),
      );

      final decodesBefore = NutritionService.debugDecodeCount;
      await service.saveMealEntry(entry);
      await service.addHydration(500);
      await service.addSupplement(
        SupplementRoutineEntry(
          id: 'sup_1',
          name: 'Magnesium',
          dosage: '400 mg',
          isTaken: true,
          timestamp: DateTime(2026, 5, 1, 9),
          timeOfDay: 'morning',
        ),
      );
      await service.saveGlucoseReading(
        GlucoseReading(
          id: 'glu_1',
          valueMmol: 5.2,
          timestamp: DateTime(2026, 5, 1, 7),
          state: 'fasting',
        ),
      );

      // Subsequent reads immediately after write-through must hit cache with 0 re-decodes.
      final decodesAfterWrites = NutritionService.debugDecodeCount;
      final meals = await service.getMealEntries();
      final hydration = await service.getHydrationEntries();
      final supplements = await service.getSupplementEntries();
      final glucose = await service.getGlucoseReadings();

      expect(meals.length, 1);
      expect(hydration.length, 1);
      expect(supplements.length, 1);
      expect(glucose.length, 1);
      expect(NutritionService.debugDecodeCount, decodesAfterWrites);
      expect(decodesAfterWrites, decodesBefore);

      // After clearCache(), reads reload cleanly from storage.
      NutritionService.clearCache();
      expect((await service.getMealEntries()).length, 1);
      expect(NutritionService.debugDecodeCount, greaterThan(0));
    },
  );
}
