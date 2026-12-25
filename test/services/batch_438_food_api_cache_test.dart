import 'package:athletics_app/models/nutrition_models.dart';
import 'package:athletics_app/services/nutrition/food_api_service.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    FoodApiService.clearCache();
    await OfflineModeService.instance.setOfflineMode(true);
  });

  tearDown(() async {
    await OfflineModeService.instance.setOfflineMode(false);
    FoodApiService.clearCache();
  });

  test(
    'incremental search cache updates avoid full Food.fromJson rebuilds',
    () async {
      final prefs = await SharedPreferences.getInstance();
      final service = FoodApiService(prefs);

      service.saveSearchToCacheForTesting('oats', [
        Food(
          id: 'o1',
          name: 'Rolled Oats',
          calories: 380,
          protein: 13,
          carbs: 66,
          fat: 7,
        ),
      ]);
      service.saveSearchToCacheForTesting('banana', [
        Food(
          id: 'b1',
          name: 'Banana',
          calories: 89,
          protein: 1.1,
          carbs: 23,
          fat: 0.3,
        ),
      ]);

      final results = await service.searchFoods('oats');
      expect(results.any((f) => f.id == 'o1'), isTrue);
      // Saving incrementally updates _cachedSearchFoods directly without rebuilding from JSON.
      expect(FoodApiService.debugFoodFromJsonRebuildCount, 0);

      FoodApiService.clearCache();
      expect(FoodApiService.debugSearchCacheDecodeCount, 0);
      expect(FoodApiService.debugFoodFromJsonRebuildCount, 0);
    },
  );
}
