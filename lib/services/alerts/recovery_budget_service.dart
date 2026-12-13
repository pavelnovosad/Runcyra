import 'package:flutter/material.dart';

import '../../models/data_truth_models.dart';
import '../../models/execution_dose_models.dart';
import '../../models/nutrition_command_models.dart';
import '../../models/performance_center_snapshot.dart';
import '../../models/recovery_budget_models.dart';
import '../../models/sleep_command_models.dart';
import '../../models/user_profile.dart';
import '../nutrition/nutrition_command_service.dart';
import '../performance/performance_center_service.dart';
import '../truth/data_truth_service.dart';
import '../wellness/sleep_command_service.dart';
import 'decision_drift_guard_service.dart';
import 'execution_dose_service.dart';
import '../../models/decision_drift_guard_models.dart';

class RecoveryBudgetService {
  RecoveryBudgetService({
    PerformanceCenterService? performanceCenterService,
    NutritionCommandService? nutritionCommandService,
    SleepCommandService? sleepCommandService,
    DataTruthService? dataTruthService,
    DecisionDriftGuardService? decisionDriftGuardService,
    ExecutionDoseService? executionDoseService,
  }) : _performanceCenterService =
           performanceCenterService ?? PerformanceCenterService(),
       _nutritionCommandService =
           nutritionCommandService ?? NutritionCommandService(),
       _sleepCommandService = sleepCommandService ?? SleepCommandService(),
       _dataTruthService = dataTruthService ?? DataTruthService(),
       _decisionDriftGuardService =
           decisionDriftGuardService ?? DecisionDriftGuardService(),
       _executionDoseService = executionDoseService ?? ExecutionDoseService();

  final PerformanceCenterService _performanceCenterService;
  final NutritionCommandService _nutritionCommandService;
  final SleepCommandService _sleepCommandService;
  final DataTruthService _dataTruthService;
  final DecisionDriftGuardService _decisionDriftGuardService;
  final ExecutionDoseService _executionDoseService;

  Future<RecoveryBudgetSnapshot> build({required UserProfile profile}) async {
    final performance = await _performanceCenterService.build(profile: profile);
    final nutrition = await _nutritionCommandService.build();
    final sleep = await _sleepCommandService.build();
    final truth = await _dataTruthService.build(profile: profile);
    final drift = await _decisionDriftGuardService.build(profile: profile);
    final dose = await _executionDoseService.build(profile: profile);

    final reserve = _reserveScore(
      performance: performance,
      nutrition: nutrition,
      sleep: sleep,
      truth: truth,
    );
    final burnRate = _burnRate(
      performance: performance,
      drift: drift,
      dose: dose,
    );
    final available = ((reserve * 0.58) + ((100 - burnRate) * 0.42))
        .round()
        .clamp(0, 100);
    final score =
        ((available * 0.34) +
                (reserve * 0.24) +
                ((100 - burnRate) * 0.22) +
                (truth.commandScore * 0.10) +
                (sleep.nextDayProtectionScore * 0.10))
            .round()
            .clamp(0, 100);

    return RecoveryBudgetSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Budget Strong'
          : score >= 68
          ? 'Budget Usable'
          : 'Budget Thin',
      commandSummary:
          'This layer is stronger than a plain readiness score because it shows how much real recovery capacity is still available before the system starts borrowing from tomorrow.',
      metrics: _buildMetrics(
        reserve: reserve,
        burnRate: burnRate,
        available: available,
        performance: performance,
        nutrition: nutrition,
        sleep: sleep,
        truth: truth,
      ),
      lanes: _buildLanes(
        reserve: reserve,
        burnRate: burnRate,
        available: available,
        performance: performance,
        nutrition: nutrition,
        sleep: sleep,
        drift: drift,
        dose: dose,
      ),
      evidence: _buildEvidence(
        performance: performance,
        nutrition: nutrition,
        sleep: sleep,
        truth: truth,
        drift: drift,
        dose: dose,
      ),
    );
  }

  List<RecoveryBudgetMetric> _buildMetrics({
    required int reserve,
    required int burnRate,
    required int available,
    required PerformanceCenterSnapshot performance,
    required NutritionCommandSnapshot nutrition,
    required SleepCommandSnapshot sleep,
    required DataTruthSnapshot truth,
  }) {
    return <RecoveryBudgetMetric>[
      RecoveryBudgetMetric(
        label: 'Recovery reserve',
        value: '$reserve',
        unit: '/100',
        status: reserve >= 78
            ? 'Buffered'
            : reserve >= 62
            ? 'Usable'
            : 'Low reserve',
        summary:
            'Reserve shows how much real physiological support is available from sleep, fuel, and body energy before extra pressure starts costing tomorrow.',
        progress: reserve / 100,
        accent: const Color(0xFF22C55E),
      ),
      RecoveryBudgetMetric(
        label: 'Burn rate',
        value: '$burnRate',
        unit: '/100',
        status: burnRate <= 32
            ? 'Contained'
            : burnRate <= 48
            ? 'Moderate'
            : 'Hot',
        summary:
            'Burn rate combines current load mismatch, drift friction, and prescribed force so the app can see how fast the day is spending the budget.',
        progress: burnRate / 100,
        accent: const Color(0xFFF97316),
      ),
      RecoveryBudgetMetric(
        label: 'Available budget',
        value: '$available',
        unit: '/100',
        status: available >= 76
            ? 'Room to push'
            : available >= 60
            ? 'Selective room'
            : 'Protect the floor',
        summary:
            'Available budget is the operating number that decides how much additional pressure the day can safely absorb.',
        progress: available / 100,
        accent: const Color(0xFF06B6D4),
      ),
      RecoveryBudgetMetric(
        label: 'Tomorrow protection',
        value: '${sleep.nextDayProtectionScore}',
        unit: '/100',
        status: sleep.sleepLabel,
        summary:
            'The budget should shrink whenever the next-day protection layer is already weak, even if the current moment still feels productive.',
        progress: sleep.nextDayProtectionScore / 100,
        accent: const Color(0xFF8B5CF6),
      ),
      RecoveryBudgetMetric(
        label: 'Truth support',
        value: '${truth.commandScore}',
        unit: '/100',
        status: truth.commandLabel,
        summary:
            'A premium budget system should admit when the underlying synced evidence is too thin to support a hard budget call.',
        progress: truth.commandScore / 100,
        accent: const Color(0xFF14B8A6),
      ),
    ];
  }

  List<RecoveryBudgetLane> _buildLanes({
    required int reserve,
    required int burnRate,
    required int available,
    required PerformanceCenterSnapshot performance,
    required NutritionCommandSnapshot nutrition,
    required SleepCommandSnapshot sleep,
    required DecisionDriftGuardSnapshot drift,
    required ExecutionDoseSnapshot dose,
  }) {
    final primaryDose = dose.doses.isNotEmpty
        ? dose.doses.first.doseLabel
        : 'Hold';
    return <RecoveryBudgetLane>[
      RecoveryBudgetLane(
        title: 'Core recovery budget',
        budgetLabel: available >= 76
            ? 'Push budget open'
            : available >= 60
            ? 'Budget selective'
            : 'Budget defensive',
        availableLabel: '$available/100 available recovery room',
        pressureLabel:
            '${performance.todaysTrainingLoad.toStringAsFixed(0)} load • burn $burnRate/100',
        protectionLabel: available >= 76
            ? 'The system can afford a stronger move without obvious borrowing from tomorrow'
            : available >= 60
            ? 'Spend only on the highest-leverage move'
            : 'Protect tomorrow before adding more pressure',
        whyItMatters:
            'This matters because even a strong day should know how much real room is left before it starts spending recovery it has not earned.',
        accent: _budgetAccent(available),
        progress: available / 100,
      ),
      RecoveryBudgetLane(
        title: 'Fuel-backed budget',
        budgetLabel: nutrition.fuelScore >= 78
            ? 'Fuel support strong'
            : nutrition.fuelScore >= 62
            ? 'Fuel support partial'
            : 'Fuel support weak',
        availableLabel:
            '${nutrition.fuelScore}/100 fuel • ${performance.bodyEnergy}/100 body energy',
        pressureLabel:
            '${(performance.hydrationProgress * 100).round()}% hydration • ${nutrition.todayMealsCount} meals logged',
        protectionLabel: nutrition.fuelScore >= 78
            ? 'Nutrition is helping defend the budget instead of draining it'
            : nutrition.fuelScore >= 62
            ? 'Fuel is usable, but not enough to justify careless pressure'
            : 'Low fuel turns any extra push into budget debt faster',
        whyItMatters:
            'Recovery capacity is not just a sleep story. It has to be supported by enough energy, hydration, and nutrient closure.',
        accent: _budgetAccent(nutrition.fuelScore),
        progress: nutrition.fuelScore / 100,
      ),
      RecoveryBudgetLane(
        title: 'Dose affordability',
        budgetLabel: primaryDose == 'Full'
            ? 'Full dose affordable'
            : primaryDose == 'Standard'
            ? 'Standard dose only'
            : primaryDose == 'Light'
            ? 'Light dose ceiling'
            : 'No active dose budget',
        availableLabel: '${dose.commandScore}/100 dose confidence',
        pressureLabel:
            '${drift.commandScore}/100 drift guard • ${sleep.nextDayProtectionScore}/100 tomorrow protection',
        protectionLabel: primaryDose == 'Full'
            ? 'The budget can afford the strongest safe intervention'
            : primaryDose == 'Standard'
            ? 'Use the move, but do not overspend with extra layers'
            : primaryDose == 'Light'
            ? 'Only a stabilizing fraction fits inside the remaining budget'
            : 'Hold force until recovery room improves',
        whyItMatters:
            'The right intervention still needs an affordable dose. This lane keeps the app from prescribing more force than the body can currently absorb.',
        accent: _budgetAccent(dose.commandScore),
        progress: dose.commandScore / 100,
      ),
    ];
  }

  List<RecoveryBudgetEvidenceRow> _buildEvidence({
    required PerformanceCenterSnapshot performance,
    required NutritionCommandSnapshot nutrition,
    required SleepCommandSnapshot sleep,
    required DataTruthSnapshot truth,
    required DecisionDriftGuardSnapshot drift,
    required ExecutionDoseSnapshot dose,
  }) {
    return <RecoveryBudgetEvidenceRow>[
      RecoveryBudgetEvidenceRow(
        label: 'Body energy',
        value: '${performance.bodyEnergy}/100',
        source: 'Performance Lab',
        contextLabel: performance.edgeLabel,
        accent: const Color(0xFF22C55E),
      ),
      RecoveryBudgetEvidenceRow(
        label: 'Today load alignment',
        value: '${performance.loadAlignment}/100',
        source: 'Training + readiness sync',
        contextLabel:
            '${performance.todaysTrainingLoad.toStringAsFixed(0)} load today',
        accent: const Color(0xFFF97316),
      ),
      RecoveryBudgetEvidenceRow(
        label: 'Fuel readiness',
        value: '${nutrition.fuelScore}/100',
        source: 'Nutrition Command',
        contextLabel:
            '${nutrition.todayMealsCount} meals • ${nutrition.todayHydrationMl.toStringAsFixed(0)} ml',
        accent: const Color(0xFF06B6D4),
      ),
      RecoveryBudgetEvidenceRow(
        label: 'Tomorrow protection',
        value: '${sleep.nextDayProtectionScore}/100',
        source: 'Sleep Command',
        contextLabel: sleep.sleepLabel,
        accent: const Color(0xFF8B5CF6),
      ),
      RecoveryBudgetEvidenceRow(
        label: 'Drift guard',
        value: '${drift.commandScore}/100',
        source: 'Decision Drift Guard',
        contextLabel: drift.commandLabel,
        accent: const Color(0xFFF97316),
      ),
      RecoveryBudgetEvidenceRow(
        label: 'Dose confidence',
        value: '${dose.commandScore}/100',
        source: 'Execution Dose',
        contextLabel: dose.doses.isEmpty
            ? dose.commandLabel
            : dose.doses.first.doseLabel,
        accent: const Color(0xFF22C55E),
      ),
      RecoveryBudgetEvidenceRow(
        label: 'Truth support',
        value: '${truth.commandScore}/100',
        source: 'Data Truth',
        contextLabel: truth.commandLabel,
        accent: const Color(0xFF14B8A6),
      ),
    ];
  }

  int _reserveScore({
    required PerformanceCenterSnapshot performance,
    required NutritionCommandSnapshot nutrition,
    required SleepCommandSnapshot sleep,
    required DataTruthSnapshot truth,
  }) {
    return ((performance.bodyEnergy * 0.34) +
            (sleep.nextDayProtectionScore * 0.30) +
            (nutrition.fuelScore * 0.22) +
            (truth.commandScore * 0.14))
        .round()
        .clamp(0, 100);
  }

  int _burnRate({
    required PerformanceCenterSnapshot performance,
    required DecisionDriftGuardSnapshot drift,
    required ExecutionDoseSnapshot dose,
  }) {
    final loadSpend = (100 - performance.loadAlignment).clamp(0, 100);
    final driftSpend = (100 - drift.commandScore).clamp(0, 100);
    final doseSpend = dose.doses.isEmpty
        ? 22
        : switch (dose.doses.first.doseLabel) {
            'Full' => 74,
            'Standard' => 56,
            'Light' => 34,
            _ => 18,
          };
    return ((loadSpend * 0.42) + (driftSpend * 0.34) + (doseSpend * 0.24))
        .round()
        .clamp(0, 100);
  }

  Color _budgetAccent(int score) {
    if (score >= 76) {
      return const Color(0xFF22C55E);
    }
    if (score >= 60) {
      return const Color(0xFF06B6D4);
    }
    return const Color(0xFFF97316);
  }
}
