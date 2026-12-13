import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/models/nutrition_models.dart';
import 'package:athletics_app/models/training_plan.dart';
import 'package:athletics_app/services/nutrition/recommendation_service.dart';
import 'package:athletics_app/services/nutrition/smart_food_nlp_parser.dart';

void main() {
  test(
    'SmartFoodNlpParser parses Czech natural meal sentence into structured items',
    () {
      final items = SmartFoodNlpParser.parse(
        '3 míchaná vejce, 2 krajíce žitného chleba a 1 banán + kafe',
      );

      expect(items.length, equals(4));
      expect(items[0].food.name, contains('Vejce'));
      expect(items[0].amountGramsOrMl, equals(165.0)); // 3 * 55g
      expect(items[1].food.name, contains('Žitný chléb'));
      expect(items[1].amountGramsOrMl, equals(100.0)); // 2 * 50g
      expect(items[2].food.name, contains('Banán'));
      expect(items[2].amountGramsOrMl, equals(120.0));
      expect(items[3].caffeineMg, greaterThan(40.0));
    },
  );

  test(
    'RecommendationService scales carbs dynamically for intervals, carb-loading and strength',
    () {
      final service = RecommendationService();
      final profile = UserNutritionProfile(
        gender: 'male',
        age: 29,
        weightKg: 70.0,
        heightCm: 178.0,
        activityLevel: 'active',
        goal: 'maintain',
      );

      final base = service.calculateTargets(profile);

      final intervalDirective = service.calculateDynamicTrainingTargets(
        profile,
        todayPlanned: PlannedWorkout(
          id: 'p1',
          day: WeekDay.tuesday,
          type: TrainingType.intervals,
          title: '5x1km',
        ),
      );
      expect(
        intervalDirective.targets[MacroMetric.carbs]!,
        greaterThan(base[MacroMetric.carbs]!),
      );
      expect(intervalDirective.waterDeltaMl, greaterThan(0));

      final raceLoading = service.calculateDynamicTrainingTargets(
        profile,
        daysToRace: 2,
      );
      expect(raceLoading.dayTypeLabel, contains('Carb-Loading'));
      expect(
        raceLoading.targets[MacroMetric.carbs]!,
        greaterThan(base[MacroMetric.carbs]!),
      );

      final strengthDirective = service.calculateDynamicTrainingTargets(
        profile,
        lowerBodyFatigue: 0.7,
      );
      expect(
        strengthDirective.targets[MacroMetric.protein]!,
        greaterThanOrEqualTo(70.0 * 2.1),
      );
    },
  );

  test('evaluateEnergyAvailabilityRisk detects RED-S below 30 kcal/kg FFM', () {
    final service = RecommendationService();

    final reds = service.evaluateEnergyAvailabilityRisk(
      avgDailyIntakeKcal: 1800,
      avgDailyExerciseKcal: 700,
      weightKg: 65,
    );
    expect(reds.isAtRisk, isTrue);
    expect(reds.severity, equals('reds_risk'));

    final optimal = service.evaluateEnergyAvailabilityRisk(
      avgDailyIntakeKcal: 2900,
      avgDailyExerciseKcal: 500,
      weightKg: 65,
    );
    expect(optimal.isAtRisk, isFalse);
    expect(optimal.severity, equals('optimal'));
  });
}
