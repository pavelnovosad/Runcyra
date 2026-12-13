import 'package:athletics_app/models/performance_center_snapshot.dart';
import 'package:athletics_app/models/recovery_center_models.dart';
import 'package:athletics_app/models/wellness_functional_age.dart';
import 'package:athletics_app/models/wellness_snapshot.dart';
import 'package:athletics_app/services/recovery/recovery_center_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RecoveryCenterService', () {
    test('builds protect-oriented recovery center when readiness is weak', () {
      final service = RecoveryCenterService();

      final snapshot = service.build(
        performance: _performance(
          edgeScore: 48,
          readiness: 52,
          bodyEnergy: 49,
          fuelScore: 58,
          loadAlignment: 44,
          connectedSources: 1,
        ),
      );

      expect(snapshot.label, 'Protect');
      expect(snapshot.summary, contains('protect tomorrow'));
      expect(snapshot.actions.first.route, RecoveryCenterActionRoute.training);
      expect(
        snapshot.actions.any(
          (action) => action.route == RecoveryCenterActionRoute.nutrition,
        ),
        isTrue,
      );
      expect(
        snapshot.actions.any(
          (action) =>
              action.route == RecoveryCenterActionRoute.sleep ||
              action.route == RecoveryCenterActionRoute.signals,
        ),
        isTrue,
      );
    });

    test('builds build-oriented recovery center when support is solid', () {
      final service = RecoveryCenterService();

      final snapshot = service.build(
        performance: _performance(
          edgeScore: 76,
          readiness: 79,
          bodyEnergy: 81,
          fuelScore: 84,
          loadAlignment: 78,
          connectedSources: 3,
        ),
      );

      expect(snapshot.label, 'Build');
      expect(snapshot.readinessValue, contains('79/100'));
      expect(snapshot.functionalAgeLabel, contains('Younger'));
      expect(
        snapshot.actions.first.title,
        contains('Keep the session precise'),
      );
      expect(snapshot.actions.length, 3);
    });
  });
}

PerformanceCenterSnapshot _performance({
  required int edgeScore,
  required int readiness,
  required int bodyEnergy,
  required int fuelScore,
  required int loadAlignment,
  required int connectedSources,
}) {
  return PerformanceCenterSnapshot(
    generatedAt: DateTime(2026, 5, 22),
    edgeScore: edgeScore,
    edgeLabel: 'Label',
    edgeSummary: 'Edge summary',
    bodyEnergy: bodyEnergy,
    loadAlignment: loadAlignment,
    fuelScore: fuelScore,
    connectedSources: connectedSources,
    metrics: const <PerformanceCenterMetric>[],
    callouts: const <PerformanceCenterCallout>[
      PerformanceCenterCallout(
        title: 'Lead',
        body: 'Lead context',
        positive: false,
      ),
    ],
    journalPulses: const <PerformanceCenterJournalPulse>[],
    todaysTrainingLoad: 42,
    rollingTrainingLoad: 210,
    hydrationProgress: 0.82,
    proteinProgress: 0.88,
    carbProgress: 0.80,
    calorieProgress: 0.78,
    wellnessSnapshot: _wellness(readiness),
    functionalAgeInsight: const WellnessFunctionalAgeInsight(
      chronologicalAge: 30,
      functionalAge: 28.4,
      deltaYears: -1.6,
      statusLabel: 'Younger',
      summary: 'Good trend.',
      paceOfAging: -0.2,
      paceLabel: 'Improving',
      contributors: <WellnessFunctionalAgeContributor>[],
      missingSignals: <String>[],
    ),
  );
}

WellnessSnapshot _wellness(int readiness) {
  return WellnessSnapshot(
    readinessTitle: readiness >= 75 ? 'Ready' : 'Fragile',
    readinessScore: readiness,
    recoverySummary: 'Recovery summary',
    morningBrief: 'Morning brief',
    refreshedAt: DateTime(2026, 5, 22),
    metrics: const <WellnessMetric>[],
    insights: const <WellnessInsight>[],
    highlights: const <WellnessHighlight>[],
    breakdown: const <WellnessScoreBreakdown>[],
    dailySummaries: const <WellnessDailySummary>[],
    actionPlan: const WellnessActionPlan(
      label: 'Protect',
      title: 'Protect today',
      body: 'Reduce friction.',
      trainingContext: 'Stay measured.',
    ),
    confidence: const WellnessConfidence(
      score: 74,
      label: 'Trusted',
      summary: 'Enough signal.',
      missingSignals: <String>[],
    ),
    alerts: readiness < 65
        ? const <WellnessAlert>[
            WellnessAlert(
              title: 'Low readiness',
              body: 'Protect the day.',
              severity: WellnessAlertSeverity.caution,
            ),
          ]
        : const <WellnessAlert>[],
    scoreDrivers: const <WellnessScoreDriver>[],
    weeklyReview: const WellnessWeeklyReview(
      averageReadiness: 71,
      bestDayLabel: 'Tue',
      bestDayScore: 82,
      worstDayLabel: 'Thu',
      worstDayScore: 55,
      limitingFactor: 'Sleep drift',
    ),
    sleepCoach: const WellnessSleepCoach(
      title: 'Sleep coach',
      body: 'Protect bedtime.',
      targetBedtime: '22:30',
      regularityGapMinutes: 20,
    ),
    sleepNeed: const WellnessSleepNeed(
      recommendedMinutes: 510,
      baselineMinutes: 480,
      strainAdjustmentMinutes: 10,
      debtAdjustmentMinutes: 35,
      label: 'Sleep need',
      summary: 'Sleep target adjusted.',
    ),
    strainTarget: const WellnessStrainTarget(
      target: 58,
      minimum: 35,
      optimalLow: 45,
      optimalHigh: 65,
      cap: 80,
      label: 'Controlled',
      summary: 'Stay measured.',
    ),
    isLive: false,
    recoveryDebt: 12.0,
  );
}
