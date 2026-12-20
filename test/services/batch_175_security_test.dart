import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/nutrition_models.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/map/saved_routes_service.dart';
import 'package:athletics_app/services/nutrition/food_api_service.dart';
import 'package:athletics_app/services/nutrition/nutrition_service.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/social/feed_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Batch 175 sign-out cache isolation', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SecureStorageService.instance.setMockInitialized(healthy: true);
      FoodApiService.clearCache();
      NutritionService.clearCache();
      SavedRoutesService.clearCache();
      FeedService.instance.clearCache();
    });

    tearDown(() {
      NutritionService.cancelPendingCoachRefresh();
    });

    test('FoodApiService clearCache drops in-flight async cache write', () async {
      final prefs = await SharedPreferences.getInstance();
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'status': 1,
            'product': {
              'code': '9999999999999',
              'product_name': 'Stale Account Food',
              'brands': 'PrevUser',
              'nutriments': {
                'energy-kcal_100g': 200,
                'proteins_100g': 10,
                'carbohydrates_100g': 20,
                'fat_100g': 8,
              },
            },
          }),
          200,
        );
      });

      final prevOffline = OfflineModeService.instance.isOfflineMode;
      await OfflineModeService.instance.setOfflineMode(false);
      try {
        final api = FoodApiService(prefs, client: mockClient);
        final food = await api.getFoodByBarcode('9999999999999');
        expect(food, isNotNull);

        // Immediately clear cache (simulating sign-out before unawaited persist completes).
        FoodApiService.clearCache();
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(prefs.getString('food_barcode_cache'), isNull);
      } finally {
        await OfflineModeService.instance.setOfflineMode(prevOffline);
      }
    });

    test('AwsBackupService.clearLocalData wipes all new static caches', () async {
      final prefs = await SharedPreferences.getInstance();
      final nutrition = NutritionService(prefs);
      final food = Food(
        id: 'sec_food',
        name: 'Private Meal',
        calories: 500,
        protein: 30,
        carbs: 40,
        fat: 15,
      );
      await nutrition.saveMealEntriesBatch([
        FoodEntry(
          id: 'sec_meal_1',
          food: food,
          amount: 100,
          timestamp: DateTime.utc(2026, 12, 20),
          mealType: MealType.lunch,
        ),
      ]);
      await SavedRoutesService().save(
        SavedRoute(
          id: 'sec_route_1',
          name: 'Home Loop',
          distanceKm: 5.0,
          elevationGainMeters: 30,
          activityType: ActivityType.running,
          savedAt: DateTime.utc(2026, 12, 20),
          source: 'planner',
          points: [
            LatLng(latitude: 50.08, longitude: 14.42),
            LatLng(latitude: 50.09, longitude: 14.43),
          ],
        ),
      );
      expect(await nutrition.getMealEntries(), hasLength(1));
      expect(await SavedRoutesService().loadAll(), hasLength(1));

      try {
        await AwsBackupService.instance.clearLocalData();
      } catch (_) {
        // Native plugin channels (path_provider/widget store) may throw in unit tests
        // after prefs/Hive/caches are cleared; verify caches directly below.
      }

      expect(await nutrition.getMealEntries(), isEmpty);
      expect(await SavedRoutesService().loadAll(), isEmpty);
    });
  });
}
