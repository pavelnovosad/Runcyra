import 'package:athletics_app/models/nutrition_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Batch 210 defaultMealTypeForTime (4c31360d)', () {
    test('maps morning hours (<11) to breakfast', () {
      expect(
        defaultMealTypeForTime(DateTime(2026, 12, 20, 7, 30)),
        MealType.breakfast,
      );
      expect(
        defaultMealTypeForTime(DateTime(2026, 12, 20, 10, 59)),
        MealType.breakfast,
      );
    });

    test('maps midday hours (11..14) to lunch', () {
      expect(
        defaultMealTypeForTime(DateTime(2026, 12, 20, 11, 0)),
        MealType.lunch,
      );
      expect(
        defaultMealTypeForTime(DateTime(2026, 12, 20, 14, 59)),
        MealType.lunch,
      );
    });

    test('maps afternoon hours (15..17) to snack', () {
      expect(
        defaultMealTypeForTime(DateTime(2026, 12, 20, 15, 0)),
        MealType.snack,
      );
      expect(
        defaultMealTypeForTime(DateTime(2026, 12, 20, 17, 59)),
        MealType.snack,
      );
    });

    test('maps evening hours (>=18) to dinner', () {
      expect(
        defaultMealTypeForTime(DateTime(2026, 12, 20, 18, 0)),
        MealType.dinner,
      );
      expect(
        defaultMealTypeForTime(DateTime(2026, 12, 20, 22, 15)),
        MealType.dinner,
      );
    });
  });
}
