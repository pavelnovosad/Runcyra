import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/training_plan.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/training/adaptive_plan_companion_service.dart';
import 'package:athletics_app/services/training/training_plan_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'applyLifeModeToWeekPlan transforms workouts safely for illness and vacation',
    () {
      final week = WeeklyPlan(
        id: 'w_test',
        name: 'Týden 4',
        weekStartDate: DateTime(2026, 11, 23),
        totalPlannedDistance: 30.0,
        totalPlannedDuration: const Duration(minutes: 180),
        workouts: [
          PlannedWorkout(
            id: 'tue',
            day: WeekDay.tuesday,
            type: TrainingType.intervals,
            title: '5x1000m',
            plannedDistance: 12.0,
            plannedDuration: const Duration(minutes: 60),
          ),
          PlannedWorkout(
            id: 'sun',
            day: WeekDay.sunday,
            type: TrainingType.longRun,
            title: 'Long Run',
            plannedDistance: 18.0,
            plannedDuration: const Duration(minutes: 120),
          ),
        ],
      );

      final illnessPlan = AdaptivePlanCompanionService.instance
          .applyLifeModeToWeekPlan(
            week,
            PlanLifeModeState(
              mode: PlanLifeMode.illness,
              startedAt: DateTime.now(),
            ),
          );
      expect(
        illnessPlan.workouts.every((w) => w.type == TrainingType.rest),
        isTrue,
      );
      expect(illnessPlan.totalPlannedDistance, equals(0.0));

      final vacationPlan = AdaptivePlanCompanionService.instance
          .applyLifeModeToWeekPlan(
            week,
            PlanLifeModeState(
              mode: PlanLifeMode.vacation,
              startedAt: DateTime.now(),
            ),
          );
      expect(vacationPlan.totalPlannedDistance, closeTo(21.0, 0.2));
      expect(vacationPlan.workouts.first.type, equals(TrainingType.easyRun));
    },
  );

  test('evaluatePaceInsights detects sustained fitness progression', () {
    final now = DateTime.now();
    final sessions = <TrainingSession>[
      // 3 recent faster runs at lower HR
      for (int i = 0; i < 3; i++)
        TrainingSession(
          id: 'recent_$i',
          dateTime: now.subtract(Duration(days: i)),
          distance: 8.0,
          duration: const Duration(minutes: 36),
          heartRateZone: 3,
          paceZone: 3,
          perceivedExertion: 6,
          averagePace: 270.0, // 4:30/km
          averageHeartRate: 152.0,
        ),
      // 4 older baseline runs slower at higher HR
      for (int i = 4; i < 8; i++)
        TrainingSession(
          id: 'base_$i',
          dateTime: now.subtract(Duration(days: i)),
          distance: 8.0,
          duration: const Duration(minutes: 38),
          heartRateZone: 3,
          paceZone: 3,
          perceivedExertion: 7,
          averagePace: 285.0, // 4:45/km
          averageHeartRate: 156.0,
        ),
    ];

    final insight = AdaptivePlanCompanionService.instance.evaluatePaceInsights(
      sessions,
    );
    expect(insight.shouldAdjust, isTrue);
    expect(insight.suggestedDeltaSecPerKm, lessThan(0));
  });

  test(
    'evaluateClosedLoopDailyDirective integrates gym fatigue, readiness, and RED-S',
    () {
      final hardDay = PlannedWorkout(
        id: 'int1',
        day: WeekDay.tuesday,
        type: TrainingType.intervals,
        title: '6x800m',
      );

      final gymOverload = AdaptivePlanCompanionService.instance
          .evaluateClosedLoopDailyDirective(
            todayWorkout: hardDay,
            readinessScore: 72,
            lowerBodyFatigue: 0.72,
          );
      expect(gymOverload.action, equals('swap_recovery'));

      final redsWarning = AdaptivePlanCompanionService.instance
          .evaluateClosedLoopDailyDirective(
            todayWorkout: hardDay,
            readinessScore: 75,
            lowerBodyFatigue: 0.2,
            isRedsRisk: true,
          );
      expect(redsWarning.action, equals('modify_easy'));

      final greenWave = AdaptivePlanCompanionService.instance
          .evaluateClosedLoopDailyDirective(
            todayWorkout: hardDay,
            readinessScore: 90,
            lowerBodyFatigue: 0.15,
          );
      expect(greenWave.action, equals('push_harder'));
    },
  );

  test(
    'applyLifeModeToCoachPlan adapts CoachPlanBlueprint non-destructively',
    () async {
      final planService = TrainingPlanService();
      final profile = await planService.getCoachProfile();
      final snapshot = await planService.buildConnectedSnapshot(const []);
      final baseline = planService.buildCoachPlan(
        profile: profile,
        recentSessions: const [],
        snapshot: snapshot,
        weekStart: DateTime(2026, 11, 23),
      );

      final illnessCoachPlan = AdaptivePlanCompanionService.instance
          .applyLifeModeToCoachPlan(
            baseline,
            PlanLifeModeState(
              mode: PlanLifeMode.illness,
              startedAt: DateTime.now(),
            ),
          );
      expect(illnessCoachPlan.weeks.first.runningKmTarget, equals(0.0));
      expect(
        illnessCoachPlan.weeks.first.days.every(
          (d) =>
              d.strain == CoachStrain.off &&
              d.workouts.every((w) => w.type == TrainingType.rest),
        ),
        isTrue,
      );

      final restoredNormal = AdaptivePlanCompanionService.instance
          .applyLifeModeToCoachPlan(baseline, PlanLifeModeState.normal());
      expect(identical(restoredNormal, baseline), isTrue);
      expect(baseline.weeks.first.runningKmTarget, greaterThan(0.0));
    },
  );
}
