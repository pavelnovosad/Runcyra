import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/models/wellness_snapshot.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/models/training_plan.dart';
import 'package:athletics_app/services/wellness/wellness_score_calculator.dart';
import 'package:athletics_app/services/nutrition/nutrition_command_service.dart';
import 'package:athletics_app/services/training/training_plan_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Stage 7: Recovery Debt Ledger', () {
    test('calculates recovery debt based on sleep and stress deficits', () {
      final calculator = WellnessScoreCalculator.instance;
      final now = DateTime.now();
      final profile = UserProfile(name: 'Pavel', createdAt: now);

      // Create daily summaries representing low sleep (< 7h) and high stress
      final summaries = <WellnessDailySummary>[
        WellnessDailySummary(
          date: now.subtract(const Duration(days: 2)),
          readinessScore: 50,
          sleepMinutes: 360, // 6 hours (60 minutes deficit)
          steps: 5000,
          exerciseMinutes: 30,
          hrv: 40,
          restingHr: 70,
          respiratoryRate: 15,
          sleepStartMinutes: null,
          sleepEndMinutes: null,
        ),
        WellnessDailySummary(
          date: now.subtract(const Duration(days: 1)),
          readinessScore: 40,
          sleepMinutes: 300, // 5 hours (120 minutes deficit)
          steps: 12000,
          exerciseMinutes: 60,
          hrv: 35,
          restingHr: 75,
          respiratoryRate: 16,
          sleepStartMinutes: null,
          sleepEndMinutes: null,
        ),
      ];

      final snapshot = calculator.buildSnapshotFromData(
        points: const [],
        detectedSources: const [],
        now: now,
        profile: profile,
        customDailySummaries: summaries,
      );

      // Recovery debt should be greater than 0 due to low sleep and stress
      expect(snapshot.recoveryDebt, greaterThan(0));
      expect(snapshot.recoveryDebt, lessThanOrEqualTo(100));

      // Check if alert gets triggered when debt is high
      if (snapshot.recoveryDebt > 50) {
        expect(
          snapshot.alerts.any((alert) => alert.title.contains('dluh')),
          isTrue,
        );
      }
    });
  });

  group('Stage 7: Scheduled Workout Fueling', () {
    test(
      'nutrition command service timing windows for upcoming workouts',
      () async {
        final now = DateTime.now();
        final planService = TrainingPlanService();

        // Save a weekly plan with scheduled workout today
        final weekStart = now.subtract(Duration(days: now.weekday - 1));
        final todayWeekday = WeekDay.values[now.weekday - 1];

        final workout = PlannedWorkout(
          id: 'upcoming_workout_test',
          day: todayWeekday,
          type: TrainingType.intervals,
          title: 'Threshold Intervals Test',
          plannedDistance: 8.0,
          plannedDuration: const Duration(minutes: 45),
          isCompleted: false,
        );

        final weeklyPlan = WeeklyPlan(
          id: 'week_test_1',
          name: 'Stage 7 Test Week',
          weekStartDate: weekStart,
          workouts: [workout],
          totalPlannedDistance: 8.0,
          totalPlannedDuration: const Duration(minutes: 45),
        );

        await planService.saveWeeklyPlan(weeklyPlan);

        final service = NutritionCommandService();
        final snapshot = await service.build();

        // Timing windows should now contain the pre-session carbs window for the scheduled workout
        expect(
          snapshot.timingWindows.any(
            (window) => window.title.contains('Sacharidy před tréninkem'),
          ),
          isTrue,
        );
      },
    );
  });
}
