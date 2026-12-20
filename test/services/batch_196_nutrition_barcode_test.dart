import 'package:athletics_app/models/nutrition_models.dart';
import 'package:athletics_app/screens/nutrition/barcode_scanner_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final baseFood = Food(
    id: 'barcode_fallback_food_1234567890123',
    name: 'Scanned Food',
    brand: 'Barcode 1234567890123',
    calories: 0,
    protein: 0,
    carbs: 0,
    fat: 0,
    servingUnit: 'g',
    servingSize: 100,
    barcode: '1234567890123',
    isCustom: true,
  );

  group('Batch 196 unknown barcode macro entry (4c31360d)', () {
    test('rejects all-zero calories and macros', () {
      expect(
        buildBarcodeFoodFromInput(
          base: baseFood,
          name: 'Mystery bar',
          caloriesText: '',
          proteinText: '0',
          carbsText: '',
          fatText: '0',
        ),
        isNull,
      );
    });

    test('rejects negative or malformed numeric input', () {
      expect(
        buildBarcodeFoodFromInput(
          base: baseFood,
          name: 'Bar',
          caloriesText: '-50',
          proteinText: '10',
          carbsText: '20',
          fatText: '5',
        ),
        isNull,
      );
      expect(
        buildBarcodeFoodFromInput(
          base: baseFood,
          name: 'Bar',
          caloriesText: 'abc',
          proteinText: '10',
          carbsText: '20',
          fatText: '5',
        ),
        isNull,
      );
    });

    test('parses valid name and comma/dot decimal macros', () {
      final result = buildBarcodeFoodFromInput(
        base: baseFood,
        name: 'Energy Gel Cola',
        caloriesText: '110',
        proteinText: '0,5',
        carbsText: '27.2',
        fatText: '',
      );
      expect(result, isNotNull);
      expect(result!.name, 'Energy Gel Cola');
      expect(result.calories, 110);
      expect(result.protein, 0.5);
      expect(result.carbs, 27.2);
      expect(result.fat, 0);
      expect(result.barcode, '1234567890123');
      expect(result.isCustom, isTrue);
    });
  });
}
