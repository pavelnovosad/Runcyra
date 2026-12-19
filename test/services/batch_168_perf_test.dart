import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/nutrition_models.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/map/saved_routes_service.dart';
import 'package:athletics_app/services/news_service.dart';
import 'package:athletics_app/services/nutrition/nutrition_service.dart';
import 'package:athletics_app/services/privacy/local_backup_restore_service.dart';
import 'package:athletics_app/services/privacy/privacy_consent_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SavedRoutesService async GPX & cache', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SecureStorageService.instance.setMockInitialized(healthy: true);
      SavedRoutesService.clearCache();
    });

    test('toGpxXmlAsync round-trips cleanly', () async {
      final route = SavedRoute(
        id: 'route-async-1',
        name: 'River Loop',
        distanceKm: 4.2,
        elevationGainMeters: 45,
        activityType: ActivityType.running,
        savedAt: DateTime.utc(2026, 12, 1, 9, 0),
        source: 'planner',
        points: <LatLng>[
          LatLng(latitude: 50.08, longitude: 14.42),
          LatLng(latitude: 50.09, longitude: 14.43),
        ],
      );
      final xml = await SavedRoutesService.toGpxXmlAsync(
        route,
        applyPrivacyMask: false,
      );
      expect(xml, contains('<gpx'));
      expect(xml, contains('River Loop'));
      expect(SavedRoutesService.parseGpxRoute(xml), isNotNull);
    });
  });

  group('NewsService XML parser', () {
    test('parses RFC-2822 RSS dates without throwing and cleans HTML', () {
      const sampleXml = '''
<rss version="2.0">
  <channel>
    <item>
      <title>Championship Finals - World Athletics</title>
      <link>https://example.com/news/1</link>
      <description><![CDATA[<p>Fast &amp; exciting race</p>]]></description>
      <pubDate>Fri, 18 Dec 2026 14:30:00 GMT</pubDate>
    </item>
  </channel>
</rss>
''';
      final articles = NewsService.parseFeedXmlForTest(
        body: sampleXml,
        feedLabel: 'Test Feed',
        region: NewsRegion.world,
        isGoogleNews: true,
      );
      expect(articles, hasLength(1));
      expect(articles.first.title, 'Championship Finals');
      expect(articles.first.description, 'Fast & exciting race');
      expect(articles.first.pubDate.toUtc().year, 2026);
      expect(articles.first.pubDate.toUtc().month, 12);
      expect(articles.first.pubDate.toUtc().day, 18);
      expect(articles.first.pubDate.toUtc().hour, 14);
      expect(articles.first.pubDate.toUtc().minute, 30);
    });
  });

  group('NutritionService & LocalBackupRestoreService batching', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SecureStorageService.instance.setMockInitialized(healthy: true);
      NutritionService.clearCache();
    });

    tearDown(() {
      NutritionService.cancelPendingCoachRefresh();
    });

    test('saveMealEntriesBatch and saveGoalsBatch persist in batch', () async {
      final prefs = await SharedPreferences.getInstance();
      final nutrition = NutritionService(prefs);
      final foodA = Food(
        id: 'food_a',
        name: 'Oats',
        calories: 380,
        protein: 13,
        carbs: 66,
        fat: 7,
      );
      final foodB = Food(
        id: 'food_b',
        name: 'Banana',
        calories: 105,
        protein: 1,
        carbs: 27,
        fat: 0,
      );
      final now = DateTime.utc(2026, 12, 18, 8, 0);
      await nutrition.saveMealEntriesBatch([
        FoodEntry(
          id: 'meal_1',
          food: foodA,
          amount: 100,
          timestamp: now,
          mealType: MealType.breakfast,
        ),
        FoodEntry(
          id: 'meal_2',
          food: foodB,
          amount: 120,
          timestamp: now,
          mealType: MealType.snack,
        ),
      ]);
      await nutrition.saveGoalsBatch([
        NutritionGoal(metric: MacroMetric.calories, targetValue: 2800),
        NutritionGoal(metric: MacroMetric.protein, targetValue: 165),
      ]);

      final meals = await nutrition.getMealEntries();
      final recents = await nutrition.getRecentFoods();
      final goals = await nutrition.getGoals();
      expect(meals.map((m) => m.id), containsAll(['meal_1', 'meal_2']));
      expect(recents.map((f) => f.id), containsAll(['food_a', 'food_b']));
      expect(
        goals.firstWhere((g) => g.metric == MacroMetric.calories).targetValue,
        2800,
      );
      expect(
        goals.firstWhere((g) => g.metric == MacroMetric.protein).targetValue,
        165,
      );

      final recordedConsents = <DataCategory, bool>{};
      final result = await const LocalBackupRestoreService().applyRestore(
        BackupPreview(
          sessions: const [],
          meals: [
            FoodEntry(
              id: 'meal_3',
              food: foodA,
              amount: 80,
              timestamp: now,
              mealType: MealType.lunch,
            ),
            FoodEntry(
              id: 'meal_1',
              food: foodA,
              amount: 100,
              timestamp: now,
              mealType: MealType.breakfast,
            ),
          ],
          goals: [NutritionGoal(metric: MacroMetric.carbs, targetValue: 350)],
          consents: const {
            DataCategory.analytics: true,
            DataCategory.healthMetrics: false,
          },
        ),
        nutritionService: nutrition,
        onSetConsent: (cat, granted) async {
          recordedConsents[cat] = granted;
        },
      );

      expect(result.importedMeals, 1);
      expect(result.importedGoals, 1);
      expect(result.updatedConsents, 2);
      expect(recordedConsents, const {
        DataCategory.analytics: true,
        DataCategory.healthMetrics: false,
      });
    });
  });
}
