import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/nutrition_models.dart';
import 'package:athletics_app/services/nutrition/food_api_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FoodApiService search', () {
    test('finds supplement by brand and typo tolerant product query', () async {
      final food = Food(
        id: 'reflex_creatine',
        name: 'Creatine Monohydrate',
        brand: 'Reflex',
        calories: 0,
        protein: 0,
        carbs: 0,
        fat: 0,
        servingUnit: 'g',
        servingSize: 5,
        isSupplement: true,
      );

      SharedPreferences.setMockInitialValues({
        'nutrition_personal_library': jsonEncode([food.toJson()]),
      });
      final prefs = await SharedPreferences.getInstance();
      final service = FoodApiService(prefs);

      final results = await service.searchFoods(
        'cfreatin reflex',
        category: NutritionCategory.supplement,
      );

      expect(results, isNotEmpty);
      expect(results.first.name, 'Creatine Monohydrate');
      expect(results.first.brand, 'Reflex');
    });

    test('finds supplement by brand only query from cached library', () async {
      final food = Food(
        id: 'edubily_magnesium',
        name: 'Magnesium Bisglycinate',
        brand: 'Edubily',
        calories: 0,
        protein: 0,
        carbs: 0,
        fat: 0,
        servingUnit: 'g',
        servingSize: 2,
        isSupplement: true,
      );

      SharedPreferences.setMockInitialValues({
        'nutrition_personal_library': jsonEncode([food.toJson()]),
      });
      final prefs = await SharedPreferences.getInstance();
      final service = FoodApiService(prefs);

      final results = await service.searchFoods(
        'edubily',
        category: NutritionCategory.supplement,
      );

      expect(results, isNotEmpty);
      expect(results.first.brand, 'Edubily');
      expect(results.first.isSupplement, isTrue);
    });

    test('returns supplement fallback instead of empty results', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final service = FoodApiService(prefs);

      final results = await service.searchFoods(
        'unknown ultra creatin',
        category: NutritionCategory.supplement,
      );

      expect(results, isNotEmpty);
      expect(results.first.isSupplement, isTrue);
      expect(results.first.servingUnit, 'g');
    });

    test(
      'builds quick entry that preserves searched supplement name',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final service = FoodApiService(prefs);

        final quickEntry = service.buildQuickEntryFromQuery(
          'Reflex creatine',
          category: NutritionCategory.supplement,
        );

        expect(quickEntry, isNotNull);
        expect(quickEntry!.name, 'Reflex Creatine');
        expect(quickEntry.brand, 'Reflex');
        expect(quickEntry.isSupplement, isTrue);
      },
    );

    test('builds barcode fallback for scanned supplement', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final service = FoodApiService(prefs);

      final quickEntry = service.buildQuickEntryFromBarcode(
        '1234567890123',
        category: NutritionCategory.supplement,
      );

      expect(quickEntry, isNotNull);
      expect(quickEntry!.name, 'Scanned Supplement');
      expect(quickEntry.barcode, '1234567890123');
      expect(quickEntry.isSupplement, isTrue);
    });
  });
}
