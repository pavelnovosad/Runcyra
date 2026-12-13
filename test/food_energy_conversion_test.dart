import 'package:athletics_app/services/nutrition/food_api_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Open Food Facts reports `energy_100g` in kilojoules. The importer used to
/// fall through from `energy-kcal_100g` straight to it, so every product that
/// declares only kJ — most of the EU — was logged at 4.184x its real energy.
void main() {
  group('caloriesFromNutriments', () {
    test('uses the kcal field when the product declares one', () {
      final calories = caloriesFromNutriments(<String, dynamic>{
        'energy-kcal_100g': 250,
        'energy_100g': 1046,
      });

      expect(calories, 250);
    });

    test('converts kilojoules when only the canonical energy field exists', () {
      // 1046 kJ is the same 250 kcal yoghurt.
      final calories = caloriesFromNutriments(<String, dynamic>{
        'energy_100g': 1046,
      });

      expect(calories, closeTo(250, 1));
    });

    test('converts the explicit kilojoule field too', () {
      final calories = caloriesFromNutriments(<String, dynamic>{
        'energy-kj_100g': 2092,
      });

      expect(calories, closeTo(500, 1));
    });

    test('prefers an explicit kJ field over the canonical one', () {
      final calories = caloriesFromNutriments(<String, dynamic>{
        'energy-kj_100g': 1046,
        'energy_100g': 99999,
      });

      expect(calories, closeTo(250, 1));
    });

    test('parses values delivered as strings', () {
      expect(
        caloriesFromNutriments(<String, dynamic>{'energy-kcal_100g': '180'}),
        180,
      );
      expect(
        caloriesFromNutriments(<String, dynamic>{'energy_100g': '1046'}),
        closeTo(250, 1),
      );
    });

    test('a product with no energy at all reports zero, not a guess', () {
      expect(caloriesFromNutriments(<String, dynamic>{}), 0);
      expect(caloriesFromNutriments(<String, dynamic>{'energy_100g': 0}), 0);
      expect(caloriesFromNutriments(<String, dynamic>{'proteins_100g': 12}), 0);
    });

    test('never returns the kilojoule figure unconverted', () {
      const kj = 1046.0;
      final calories = caloriesFromNutriments(<String, dynamic>{
        'energy_100g': kj,
      });

      expect(calories, lessThan(kj / 3));
    });
  });
}
