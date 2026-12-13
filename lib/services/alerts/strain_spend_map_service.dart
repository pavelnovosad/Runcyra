import 'package:flutter/material.dart';

import '../../models/day_planner_command_models.dart';
import '../../models/execution_dose_models.dart';
import '../../models/performance_center_snapshot.dart';
import '../../models/recovery_budget_models.dart';
import '../../models/strain_spend_map_models.dart';
import '../../models/user_profile.dart';
import '../day_planner/day_planner_command_service.dart';
import '../performance/performance_center_service.dart';
import 'execution_dose_service.dart';
import 'recovery_budget_service.dart';

class StrainSpendMapService {
  StrainSpendMapService({
    PerformanceCenterService? performanceCenterService,
    DayPlannerCommandService? dayPlannerCommandService,
    RecoveryBudgetService? recoveryBudgetService,
    ExecutionDoseService? executionDoseService,
  }) : _performanceCenterService =
           performanceCenterService ?? PerformanceCenterService(),
       _dayPlannerCommandService =
           dayPlannerCommandService ?? DayPlannerCommandService(),
       _recoveryBudgetService =
           recoveryBudgetService ?? RecoveryBudgetService(),
       _executionDoseService = executionDoseService ?? ExecutionDoseService();

  final PerformanceCenterService _performanceCenterService;
  final DayPlannerCommandService _dayPlannerCommandService;
  final RecoveryBudgetService _recoveryBudgetService;
  final ExecutionDoseService _executionDoseService;

  Future<StrainSpendMapSnapshot> build({required UserProfile profile}) async {
    final performance = await _performanceCenterService.build(profile: profile);
    final planner = await _dayPlannerCommandService.build(profile: profile);
    final budget = await _recoveryBudgetService.build(profile: profile);
    final dose = await _executionDoseService.build(profile: profile);

    final lanes = _buildLanes(
      performance: performance,
      planner: planner,
      budget: budget,
      dose: dose,
    );
    final bestReturn = lanes.isEmpty ? 0.0 : lanes.first.progress;
    final spendPressure = _spendPressure(
      performance: performance,
      budget: budget,
      dose: dose,
    );
    final score =
        ((budget.commandScore * 0.30) +
                (planner.plannerScore * 0.24) +
                (performance.loadAlignment * 0.18) +
                ((100 - spendPressure) * 0.18) +
                (bestReturn * 100 * 0.10))
            .round()
            .clamp(0, 100);

    return StrainSpendMapSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Spend Map Clear'
          : score >= 68
          ? 'Spend Map Usable'
          : 'Spend Map Hot',
      commandSummary:
          'This layer is stronger than a basic load chart because it shows where the day is actually spending recovery budget and which blocks have the best return for the physiological cost.',
      metrics: _buildMetrics(
        spendPressure: spendPressure,
        performance: performance,
        planner: planner,
        budget: budget,
      ),
      lanes: lanes,
      evidence: _buildEvidence(
        performance: performance,
        planner: planner,
        budget: budget,
        dose: dose,
      ),
    );
  }

  List<StrainSpendMetric> _buildMetrics({
    required int spendPressure,
    required PerformanceCenterSnapshot performance,
    required DayPlannerCommandSnapshot planner,
    required RecoveryBudgetSnapshot budget,
  }) {
    return <StrainSpendMetric>[
      StrainSpendMetric(
        label: 'Spend pressure',
        value: '$spendPressure',
        unit: '/100',
        status: spendPressure <= 34
            ? 'Efficient'
            : spendPressure <= 52
            ? 'Manageable'
            : 'Expensive',
        summary:
            'Spend pressure shows how costly the current day structure is relative to the recovery room that is still left.',
        progress: spendPressure / 100,
        accent: const Color(0xFFF97316),
      ),
      StrainSpendMetric(
        label: 'Load match',
        value: '${performance.loadAlignment}',
        unit: '/100',
        status: performance.edgeLabel,
        summary:
            'A cleaner load match usually means the day is spending strain where the body can actually use it.',
        progress: performance.loadAlignment / 100,
        accent: const Color(0xFF22C55E),
      ),
      StrainSpendMetric(
        label: 'Execution map',
        value: '${planner.timeline.length}',
        unit: ' blocks',
        status: planner.plannerLabel,
        summary:
            'The map needs to know how many real operating blocks are competing for the same physiological budget.',
        progress: (planner.timeline.length / 6).clamp(0.0, 1.0),
        accent: const Color(0xFF06B6D4),
      ),
      StrainSpendMetric(
        label: 'Recovery room',
        value: '${budget.commandScore}',
        unit: '/100',
        status: budget.commandLabel,
        summary:
            'The spend map should always stay anchored to the actual recovery budget instead of pretending there is infinite capacity.',
        progress: budget.commandScore / 100,
        accent: const Color(0xFF8B5CF6),
      ),
    ];
  }

  List<StrainSpendLane> _buildLanes({
    required PerformanceCenterSnapshot performance,
    required DayPlannerCommandSnapshot planner,
    required RecoveryBudgetSnapshot budget,
    required ExecutionDoseSnapshot dose,
  }) {
    final doseLabel = dose.doses.isNotEmpty
        ? dose.doses.first.doseLabel
        : 'Hold';
    final budgetRoom = budget.commandScore;
    final loadPressure = (100 - performance.loadAlignment).clamp(0, 100);

    final morningCost = _costScore(
      base: 24,
      budgetRoom: budgetRoom,
      extra: doseLabel == 'Full' ? 10 : 4,
    );
    final primeCost = _costScore(
      base: 44,
      budgetRoom: budgetRoom,
      extra: performance.todaysTrainingLoad > 55 ? 16 : 8,
    );
    final middayCost = _costScore(
      base: 34,
      budgetRoom: budgetRoom,
      extra: loadPressure > 45 ? 12 : 6,
    );
    final eveningCost = _costScore(
      base: 30,
      budgetRoom: budgetRoom,
      extra: budgetRoom < 66 ? 14 : 6,
    );

    return <StrainSpendLane>[
      _lane(
        title: 'Prime work / training block',
        cost: primeCost,
        returnScore:
            ((planner.plannerScore * 0.48) +
                    (performance.edgeScore * 0.32) +
                    (budget.commandScore * 0.20))
                .round()
                .clamp(0, 100),
        riskLabel: primeCost > 58
            ? 'This block can become the most expensive part of the day if stacked too hard'
            : 'This is still the best place to spend edge if the budget holds',
      ),
      _lane(
        title: 'Midday protection window',
        cost: middayCost,
        returnScore:
            ((budget.commandScore * 0.42) +
                    ((100 - loadPressure) * 0.28) +
                    (performance.fuelScore * 0.30))
                .round()
                .clamp(0, 100),
        riskLabel: middayCost > 52
            ? 'Ignoring this window usually turns later blocks much more expensive'
            : 'This window is a cheap place to protect the rest of the map',
      ),
      _lane(
        title: 'Morning anchor',
        cost: morningCost,
        returnScore:
            ((performance.bodyEnergy * 0.34) +
                    (performance.fuelScore * 0.28) +
                    (budget.commandScore * 0.38))
                .round()
                .clamp(0, 100),
        riskLabel: morningCost > 46
            ? 'If the morning is chaotic, the whole day starts with worse spend efficiency'
            : 'This is usually the cheapest place to stabilize the rest of the day',
      ),
      _lane(
        title: 'Evening closeout',
        cost: eveningCost,
        returnScore:
            ((budget.commandScore * 0.44) +
                    (performance.wellnessSnapshot.sleepNeed.recommendedMinutes >
                                0
                            ? 72
                            : 52) *
                        0.18 +
                    (performance.wellnessSnapshot.confidence.score * 0.38))
                .round()
                .clamp(0, 100),
        riskLabel: eveningCost > 54
            ? 'This block is becoming expensive because the day is already spending into tomorrow'
            : 'A clean closeout is one of the best ways to protect next-day budget',
      ),
    ]..sort((a, b) => b.progress.compareTo(a.progress));
  }

  StrainSpendLane _lane({
    required String title,
    required int cost,
    required int returnScore,
    required String riskLabel,
  }) {
    final efficiency = (returnScore - cost + 50).clamp(0, 100);
    return StrainSpendLane(
      title: title,
      spendLabel: efficiency >= 72
          ? 'High-return spend'
          : efficiency >= 58
          ? 'Usable spend'
          : 'Expensive spend',
      costLabel: '$cost/100 physiological cost',
      returnLabel: '$returnScore/100 leverage return',
      riskLabel: riskLabel,
      protectionLabel: efficiency >= 72
          ? 'This block is worth protecting because it returns more than it costs'
          : efficiency >= 58
          ? 'Use this block carefully and avoid stacking extra load onto it'
          : 'Reduce pressure here before spending harder anywhere else',
      whyItMatters:
          'A premium strain map should show not just where effort exists, but where it is actually worth paying for.',
      accent: _accentForEfficiency(efficiency),
      progress: efficiency / 100,
    );
  }

  List<StrainSpendEvidenceRow> _buildEvidence({
    required PerformanceCenterSnapshot performance,
    required DayPlannerCommandSnapshot planner,
    required RecoveryBudgetSnapshot budget,
    required ExecutionDoseSnapshot dose,
  }) {
    return <StrainSpendEvidenceRow>[
      StrainSpendEvidenceRow(
        label: 'Today training load',
        value: performance.todaysTrainingLoad.toStringAsFixed(0),
        source: 'Training + wellness sync',
        contextLabel: '${performance.loadAlignment}/100 load match',
        accent: const Color(0xFFF97316),
      ),
      StrainSpendEvidenceRow(
        label: 'Body energy',
        value: '${performance.bodyEnergy}/100',
        source: 'Performance Lab',
        contextLabel: performance.edgeLabel,
        accent: const Color(0xFF22C55E),
      ),
      StrainSpendEvidenceRow(
        label: 'Day blocks',
        value: '${planner.timeline.length}',
        source: 'Day Planner',
        contextLabel: planner.plannerLabel,
        accent: const Color(0xFF06B6D4),
      ),
      StrainSpendEvidenceRow(
        label: 'Recovery budget',
        value: '${budget.commandScore}/100',
        source: 'Recovery Budget',
        contextLabel: budget.commandLabel,
        accent: const Color(0xFF8B5CF6),
      ),
      StrainSpendEvidenceRow(
        label: 'Dose ceiling',
        value: dose.doses.isEmpty ? 'Hold' : dose.doses.first.doseLabel,
        source: 'Execution Dose',
        contextLabel: '${dose.commandScore}/100 confidence',
        accent: const Color(0xFF14B8A6),
      ),
    ];
  }

  int _spendPressure({
    required PerformanceCenterSnapshot performance,
    required RecoveryBudgetSnapshot budget,
    required ExecutionDoseSnapshot dose,
  }) {
    final dosePressure = dose.doses.isEmpty
        ? 18
        : switch (dose.doses.first.doseLabel) {
            'Full' => 76,
            'Standard' => 58,
            'Light' => 36,
            _ => 20,
          };
    return (((100 - performance.loadAlignment) * 0.42) +
            ((100 - budget.commandScore) * 0.38) +
            (dosePressure * 0.20))
        .round()
        .clamp(0, 100);
  }

  int _costScore({
    required int base,
    required int budgetRoom,
    required int extra,
  }) {
    final budgetPenalty = budgetRoom < 70 ? ((70 - budgetRoom) * 0.45) : 0.0;
    return (base + extra + budgetPenalty).round().clamp(0, 100);
  }

  Color _accentForEfficiency(int score) {
    if (score >= 72) {
      return const Color(0xFF22C55E);
    }
    if (score >= 58) {
      return const Color(0xFF06B6D4);
    }
    return const Color(0xFFF97316);
  }
}
