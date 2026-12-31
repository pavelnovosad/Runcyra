import 'package:athletics_app/models/nutrition_models.dart';
import 'package:athletics_app/services/nutrition/nutrition_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/widgets/nutrition/nutrition_summary_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    NutritionService.clearCache();
  });

  test(
    'Daily goal overrides stay isolated by date and preserve global defaults',
    () async {
      final prefs = await SharedPreferences.getInstance();
      final service = NutritionService(prefs);

      await service.saveGoalsBatch([
        NutritionGoal(metric: MacroMetric.calories, targetValue: 2500),
        NutritionGoal(metric: MacroMetric.carbs, targetValue: 300),
      ]);

      final dayA = DateTime(2026, 5, 10);
      final dayB = DateTime(2026, 5, 11);
      await service.saveDailyGoalsOverride(dayA, [
        NutritionGoal(metric: MacroMetric.calories, targetValue: 3200),
        NutritionGoal(metric: MacroMetric.carbs, targetValue: 420),
      ]);

      expect(await service.hasDailyGoalsOverride(dayA), isTrue);
      expect(await service.hasDailyGoalsOverride(dayB), isFalse);

      final dayAGoals = await service.getGoalsForDate(dayA);
      expect(
        dayAGoals
            .firstWhere((g) => g.metric == MacroMetric.calories)
            .targetValue,
        3200,
      );
      expect(
        dayAGoals.firstWhere((g) => g.metric == MacroMetric.carbs).targetValue,
        420,
      );

      final dayBGoals = await service.getGoalsForDate(dayB);
      expect(
        dayBGoals
            .firstWhere((g) => g.metric == MacroMetric.calories)
            .targetValue,
        2500,
      );

      final globalGoals = await service.getGoals();
      expect(
        globalGoals
            .firstWhere((g) => g.metric == MacroMetric.calories)
            .targetValue,
        2500,
      );

      await service.clearDailyGoalsOverride(dayA);
      expect(await service.hasDailyGoalsOverride(dayA), isFalse);
      final resetGoals = await service.getGoalsForDate(dayA);
      expect(
        resetGoals
            .firstWhere((g) => g.metric == MacroMetric.calories)
            .targetValue,
        2500,
      );
    },
  );

  test(
    'nutrition_daily_goal_overrides is encrypted by SecureStorageService',
    () {
      expect(
        SecureStorageService.instance.isSecureKey(
          'nutrition_daily_goal_overrides',
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'NutritionSummaryCard credits burnedCalories when enabled and suppresses double-counting on overrides',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: NutritionSummaryCard(
                currentCalories: 2000,
                targetCalories: 2500,
                currentProtein: 120,
                targetProtein: 150,
                currentCarbs: 250,
                targetCarbs: 300,
                currentFat: 60,
                targetFat: 80,
                burnedCalories: 600,
                includeExerciseCalories: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('of 3100 kcal'), findsOneWidget);
      expect(find.text('1100 kcal left'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: NutritionSummaryCard(
                currentCalories: 2000,
                targetCalories: 2500,
                currentProtein: 120,
                targetProtein: 150,
                currentCarbs: 250,
                targetCarbs: 300,
                currentFat: 60,
                targetFat: 80,
                burnedCalories: 600,
                includeExerciseCalories: false,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('of 2500 kcal'), findsOneWidget);
      expect(find.text('500 kcal left'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: NutritionSummaryCard(
                currentCalories: 2000,
                targetCalories: 3000,
                currentProtein: 120,
                targetProtein: 150,
                currentCarbs: 250,
                targetCarbs: 380,
                currentFat: 60,
                targetFat: 80,
                burnedCalories: 600,
                includeExerciseCalories: true,
                isDateOverrideActive: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('of 3000 kcal'), findsOneWidget);
      expect(find.text('1000 kcal left'), findsOneWidget);
    },
  );
}
