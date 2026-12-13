import 'package:flutter/material.dart';

import '../../models/data_truth_models.dart';
import '../../models/habit_models.dart';
import '../../models/performance_center_snapshot.dart';
import '../../models/recovery_budget_models.dart';
import '../../models/recovery_debt_ledger_models.dart';
import '../../models/sleep_command_models.dart';
import '../../models/strain_spend_map_models.dart';
import '../../models/stress_cost_allocator_models.dart';
import '../../models/user_profile.dart';
import '../habits/habit_service.dart';
import '../performance/performance_center_service.dart';
import '../truth/data_truth_service.dart';
import '../wellness/sleep_command_service.dart';
import 'recovery_budget_service.dart';
import 'recovery_debt_ledger_service.dart';
import 'strain_spend_map_service.dart';

class StressCostAllocatorService {
  StressCostAllocatorService({
    PerformanceCenterService? performanceCenterService,
    HabitService? habitService,
    RecoveryBudgetService? recoveryBudgetService,
    RecoveryDebtLedgerService? recoveryDebtLedgerService,
    StrainSpendMapService? strainSpendMapService,
    SleepCommandService? sleepCommandService,
    DataTruthService? dataTruthService,
  }) : _performanceCenterService =
           performanceCenterService ?? PerformanceCenterService(),
       _habitService = habitService ?? HabitService(),
       _recoveryBudgetService =
           recoveryBudgetService ?? RecoveryBudgetService(),
       _recoveryDebtLedgerService =
           recoveryDebtLedgerService ?? RecoveryDebtLedgerService(),
       _strainSpendMapService =
           strainSpendMapService ?? StrainSpendMapService(),
       _sleepCommandService = sleepCommandService ?? SleepCommandService(),
       _dataTruthService = dataTruthService ?? DataTruthService();

  final PerformanceCenterService _performanceCenterService;
  final HabitService _habitService;
  final RecoveryBudgetService _recoveryBudgetService;
  final RecoveryDebtLedgerService _recoveryDebtLedgerService;
  final StrainSpendMapService _strainSpendMapService;
  final SleepCommandService _sleepCommandService;
  final DataTruthService _dataTruthService;

  Future<StressCostAllocatorSnapshot> build({
    required UserProfile profile,
  }) async {
    final performance = await _performanceCenterService.build(profile: profile);
    final habits = await _habitService.getDashboardSnapshot();
    final budget = await _recoveryBudgetService.build(profile: profile);
    final debt = await _recoveryDebtLedgerService.build(profile: profile);
    final spendMap = await _strainSpendMapService.build(profile: profile);
    final sleep = await _sleepCommandService.build();
    final truth = await _dataTruthService.build(profile: profile);

    final latestCheckIn = habits.latestCheckIn;
    final loggedStress = _loggedStressScore(latestCheckIn);
    final autonomicOverhead = _autonomicOverhead(
      latestCheckIn: latestCheckIn,
      performance: performance,
      budget: budget,
      debt: debt,
      sleep: sleep,
      truth: truth,
    );
    final productiveShare = _productiveShare(
      performance: performance,
      budget: budget,
      spendMap: spendMap,
      autonomicOverhead: autonomicOverhead,
    );
    final score =
        ((productiveShare * 0.34) +
                ((100 - autonomicOverhead) * 0.28) +
                (budget.commandScore * 0.16) +
                (truth.commandScore * 0.12) +
                (sleep.nextDayProtectionScore * 0.10))
            .round()
            .clamp(0, 100);

    return StressCostAllocatorSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Stress Cost Clear'
          : score >= 68
          ? 'Stress Cost Watch'
          : 'Stress Cost Hot',
      commandSummary:
          'This layer is stronger than a normal stress score because it separates productive fatigue from nervous-system cost and only prices the day from synced or explicitly logged evidence.',
      metrics: _buildMetrics(
        latestCheckIn: latestCheckIn,
        loggedStress: loggedStress,
        autonomicOverhead: autonomicOverhead,
        productiveShare: productiveShare,
        truth: truth,
      ),
      lanes: _buildLanes(
        latestCheckIn: latestCheckIn,
        performance: performance,
        budget: budget,
        debt: debt,
        spendMap: spendMap,
        sleep: sleep,
      ),
      evidence: _buildEvidence(
        latestCheckIn: latestCheckIn,
        performance: performance,
        budget: budget,
        debt: debt,
        sleep: sleep,
        truth: truth,
      ),
    );
  }

  List<StressCostMetric> _buildMetrics({
    required RecoveryCheckIn? latestCheckIn,
    required int? loggedStress,
    required int autonomicOverhead,
    required int productiveShare,
    required DataTruthSnapshot truth,
  }) {
    return <StressCostMetric>[
      StressCostMetric(
        label: 'Logged stress',
        value: loggedStress == null ? '--' : '$loggedStress',
        unit: loggedStress == null ? '' : '/100',
        status: latestCheckIn == null
            ? 'Need check-in'
            : loggedStress! <= 34
            ? 'Calm'
            : loggedStress <= 58
            ? 'Loaded'
            : 'High stress',
        summary:
            'This number comes from the latest recovery check-in, so the app can price stress cost from an explicit user signal instead of guessing it.',
        progress: (loggedStress ?? 0) / 100,
        accent: const Color(0xFFF97316),
      ),
      StressCostMetric(
        label: 'Autonomic overhead',
        value: '$autonomicOverhead',
        unit: '/100',
        status: autonomicOverhead <= 34
            ? 'Contained'
            : autonomicOverhead <= 52
            ? 'Watch'
            : 'Expensive',
        summary:
            'Autonomic overhead estimates how much of the day is becoming nervously expensive once sleep protection, body energy, and debt load are considered together.',
        progress: autonomicOverhead / 100,
        accent: const Color(0xFFEF4444),
      ),
      StressCostMetric(
        label: 'Productive share',
        value: '$productiveShare',
        unit: '/100',
        status: productiveShare >= 76
            ? 'High leverage'
            : productiveShare >= 60
            ? 'Usable'
            : 'Costly output',
        summary:
            'Productive share shows how much of the current strain still looks like useful work instead of nervous-system drag.',
        progress: productiveShare / 100,
        accent: const Color(0xFF22C55E),
      ),
      StressCostMetric(
        label: 'Truth support',
        value: '${truth.commandScore}',
        unit: '/100',
        status: truth.commandLabel,
        summary:
            'The allocator stays conservative when synced coverage is weak, because premium guidance should never pretend to know more than the data supports.',
        progress: truth.commandScore / 100,
        accent: const Color(0xFF06B6D4),
      ),
    ];
  }

  List<StressCostLane> _buildLanes({
    required RecoveryCheckIn? latestCheckIn,
    required PerformanceCenterSnapshot performance,
    required RecoveryBudgetSnapshot budget,
    required RecoveryDebtLedgerSnapshot debt,
    required StrainSpendMapSnapshot spendMap,
    required SleepCommandSnapshot sleep,
  }) {
    final loggedStress = _loggedStressScore(latestCheckIn) ?? 50;
    final morningCost =
        ((100 - performance.bodyEnergy) * 0.46 +
                (100 - sleep.nextDayProtectionScore) * 0.34 +
                loggedStress * 0.20)
            .round()
            .clamp(0, 100);
    final primeCost =
        ((performance.todaysTrainingLoad.clamp(0, 100) * 0.38) +
                ((100 - performance.loadAlignment) * 0.22) +
                loggedStress * 0.20 +
                ((100 - budget.commandScore) * 0.20))
            .round()
            .clamp(0, 100);
    final middayCost =
        ((loggedStress * 0.34) +
                ((1 - performance.hydrationProgress).clamp(0.0, 1.0) *
                    100 *
                    0.26) +
                ((100 - budget.commandScore) * 0.20) +
                ((100 - spendMap.commandScore) * 0.20))
            .round()
            .clamp(0, 100);
    final eveningCost =
        (((100 - sleep.nextDayProtectionScore) * 0.44) +
                ((100 - debt.commandScore) * 0.28) +
                loggedStress * 0.14 +
                ((100 - budget.commandScore) * 0.14))
            .round()
            .clamp(0, 100);

    return <StressCostLane>[
      _lane(
        title: 'Prime output block',
        cost: primeCost,
        stressLabel: primeCost > 58
            ? 'Strong output is getting nervously expensive'
            : 'This still looks like productive fatigue, not just stress bleed',
        returnScore:
            ((performance.loadAlignment * 0.42) +
                    (budget.commandScore * 0.32) +
                    (spendMap.commandScore * 0.26))
                .round()
                .clamp(0, 100),
        protectionLabel:
            'Watch load alignment, budget room, and the latest logged stress before pushing harder.',
      ),
      _lane(
        title: 'Midday friction window',
        cost: middayCost,
        stressLabel: middayCost > 52
            ? 'This is where background stress starts making later blocks much more expensive'
            : 'This window is still protectable before stress compounds',
        returnScore:
            ((budget.commandScore * 0.40) +
                    (performance.fuelScore * 0.30) +
                    ((100 - loggedStress) * 0.30))
                .round()
                .clamp(0, 100),
        protectionLabel:
            'Hydration, fuel closure, and a calm mid-day block usually buy down the rest of the day cheapest.',
      ),
      _lane(
        title: 'Morning stabilization',
        cost: morningCost,
        stressLabel: morningCost > 48
            ? 'The day is starting already loaded'
            : 'Morning is still a cheap place to reduce system noise',
        returnScore:
            ((performance.bodyEnergy * 0.36) +
                    (sleep.nextDayProtectionScore * 0.28) +
                    (budget.commandScore * 0.36))
                .round()
                .clamp(0, 100),
        protectionLabel:
            'A cleaner start reduces how much later strain has to be paid for with nervous-system cost.',
      ),
      _lane(
        title: 'Evening carryover gate',
        cost: eveningCost,
        stressLabel: eveningCost > 54
            ? 'Tonight is now paying for today'
            : 'The closeout still has room to stop carryover',
        returnScore:
            ((sleep.nextDayProtectionScore * 0.42) +
                    (budget.commandScore * 0.24) +
                    ((100 - loggedStress) * 0.16) +
                    (debt.commandScore * 0.18))
                .round()
                .clamp(0, 100),
        protectionLabel:
            'This gate matters because late stress cost is usually what converts a hard day into tomorrow debt.',
      ),
    ]..sort((a, b) => b.progress.compareTo(a.progress));
  }

  StressCostLane _lane({
    required String title,
    required int cost,
    required String stressLabel,
    required int returnScore,
    required String protectionLabel,
  }) {
    final leverage = (returnScore - cost + 50).clamp(0, 100);
    return StressCostLane(
      title: title,
      costLabel: '$cost/100 stress cost',
      stressLabel: stressLabel,
      returnLabel: '$returnScore/100 productive return',
      protectionLabel: protectionLabel,
      whyItMatters:
          'This lane matters because the best block is not the one that feels hardest, but the one that returns the most without quietly frying tomorrow.',
      accent: _accentForCost(cost),
      progress: leverage / 100,
    );
  }

  List<StressCostEvidenceRow> _buildEvidence({
    required RecoveryCheckIn? latestCheckIn,
    required PerformanceCenterSnapshot performance,
    required RecoveryBudgetSnapshot budget,
    required RecoveryDebtLedgerSnapshot debt,
    required SleepCommandSnapshot sleep,
    required DataTruthSnapshot truth,
  }) {
    return <StressCostEvidenceRow>[
      StressCostEvidenceRow(
        label: 'Latest logged stress',
        value: latestCheckIn == null
            ? 'No fresh check-in'
            : '${latestCheckIn.stress}/5',
        source: 'Recovery Check-in log',
        contextLabel: latestCheckIn == null
            ? 'Allocator is conservative until the user logs stress directly'
            : 'Explicit user-entered stress signal',
        accent: const Color(0xFFF97316),
      ),
      StressCostEvidenceRow(
        label: 'Body energy',
        value: '${performance.bodyEnergy}/100',
        source: 'Wellness sync',
        contextLabel: 'Used to price how costly extra pressure is right now',
        accent: const Color(0xFF22C55E),
      ),
      StressCostEvidenceRow(
        label: 'Today load',
        value: performance.todaysTrainingLoad.toStringAsFixed(0),
        source: 'Training / health sync',
        contextLabel:
            'Separates useful output from strain that is already overspending the day',
        accent: const Color(0xFF06B6D4),
      ),
      StressCostEvidenceRow(
        label: 'Tomorrow protection',
        value: '${sleep.nextDayProtectionScore}/100',
        source: 'Sleep command',
        contextLabel:
            'Late-day stress cost is stricter when tomorrow is already exposed',
        accent: const Color(0xFF8B5CF6),
      ),
      StressCostEvidenceRow(
        label: 'Recovery debt',
        value: '${debt.commandScore}/100',
        source: 'Recovery Debt Ledger',
        contextLabel:
            'Higher existing debt makes new stress cost more expensive',
        accent: const Color(0xFFEF4444),
      ),
      StressCostEvidenceRow(
        label: 'Truth support',
        value: '${truth.commandScore}/100',
        source: 'Data Truth',
        contextLabel:
            'If synced coverage is thin, the allocator deliberately lowers confidence',
        accent: const Color(0xFF14B8A6),
      ),
      StressCostEvidenceRow(
        label: 'Recovery budget',
        value: '${budget.commandScore}/100',
        source: 'Recovery Budget',
        contextLabel:
            'Stress cost is always priced against remaining capacity, not just effort',
        accent: const Color(0xFF38BDF8),
      ),
    ];
  }

  int? _loggedStressScore(RecoveryCheckIn? latestCheckIn) {
    if (latestCheckIn == null) {
      return null;
    }
    return (((latestCheckIn.stress - 1) / 4) * 100).round().clamp(0, 100);
  }

  int _autonomicOverhead({
    required RecoveryCheckIn? latestCheckIn,
    required PerformanceCenterSnapshot performance,
    required RecoveryBudgetSnapshot budget,
    required RecoveryDebtLedgerSnapshot debt,
    required SleepCommandSnapshot sleep,
    required DataTruthSnapshot truth,
  }) {
    final loggedStress = _loggedStressScore(latestCheckIn) ?? 50;
    final incompleteStressPenalty = latestCheckIn == null ? 10 : 0;
    return ((loggedStress * 0.30) +
            ((100 - performance.bodyEnergy) * 0.18) +
            ((100 - sleep.nextDayProtectionScore) * 0.18) +
            ((100 - budget.commandScore) * 0.16) +
            ((100 - debt.commandScore) * 0.10) +
            ((100 - truth.commandScore) * 0.08) +
            incompleteStressPenalty)
        .round()
        .clamp(0, 100);
  }

  int _productiveShare({
    required PerformanceCenterSnapshot performance,
    required RecoveryBudgetSnapshot budget,
    required StrainSpendMapSnapshot spendMap,
    required int autonomicOverhead,
  }) {
    return ((performance.loadAlignment * 0.34) +
            (budget.commandScore * 0.26) +
            (spendMap.commandScore * 0.22) +
            ((100 - autonomicOverhead) * 0.18))
        .round()
        .clamp(0, 100);
  }

  Color _accentForCost(int cost) {
    if (cost <= 34) {
      return const Color(0xFF22C55E);
    }
    if (cost <= 52) {
      return const Color(0xFFF59E0B);
    }
    return const Color(0xFFEF4444);
  }
}
