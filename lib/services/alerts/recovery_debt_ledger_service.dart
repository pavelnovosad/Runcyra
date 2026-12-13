import 'package:flutter/material.dart';

import '../../models/performance_center_snapshot.dart';
import '../../models/recovery_budget_models.dart';
import '../../models/recovery_debt_ledger_models.dart';
import '../../models/sleep_command_models.dart';
import '../../models/strain_spend_map_models.dart';
import '../../models/user_profile.dart';
import '../performance/performance_center_service.dart';
import '../wellness/sleep_command_service.dart';
import 'recovery_budget_service.dart';
import 'strain_spend_map_service.dart';

class RecoveryDebtLedgerService {
  RecoveryDebtLedgerService({
    PerformanceCenterService? performanceCenterService,
    SleepCommandService? sleepCommandService,
    RecoveryBudgetService? recoveryBudgetService,
    StrainSpendMapService? strainSpendMapService,
  }) : _performanceCenterService =
           performanceCenterService ?? PerformanceCenterService(),
       _sleepCommandService = sleepCommandService ?? SleepCommandService(),
       _recoveryBudgetService =
           recoveryBudgetService ?? RecoveryBudgetService(),
       _strainSpendMapService =
           strainSpendMapService ?? StrainSpendMapService();

  final PerformanceCenterService _performanceCenterService;
  final SleepCommandService _sleepCommandService;
  final RecoveryBudgetService _recoveryBudgetService;
  final StrainSpendMapService _strainSpendMapService;

  Future<RecoveryDebtLedgerSnapshot> build({
    required UserProfile profile,
  }) async {
    final performance = await _performanceCenterService.build(profile: profile);
    final sleep = await _sleepCommandService.build();
    final budget = await _recoveryBudgetService.build(profile: profile);
    final spendMap = await _strainSpendMapService.build(profile: profile);

    final debtLoad = _debtLoad(
      performance: performance,
      sleep: sleep,
      budget: budget,
      spendMap: spendMap,
    );
    final paybackPower = _paybackPower(
      performance: performance,
      sleep: sleep,
      budget: budget,
    );
    final debtBalance = (debtLoad - paybackPower + 50).clamp(0, 100);
    final score =
        (((100 - debtBalance) * 0.40) +
                (paybackPower * 0.26) +
                ((100 - debtLoad) * 0.20) +
                (sleep.nextDayProtectionScore * 0.14))
            .round()
            .clamp(0, 100);

    return RecoveryDebtLedgerSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Debt Controlled'
          : score >= 68
          ? 'Debt Watch'
          : 'Debt Rising',
      commandSummary:
          'This layer is stronger than a normal recovery trend because it tracks where today is borrowing from tomorrow and how quickly that debt is being repaid or compounded.',
      metrics: _buildMetrics(
        debtLoad: debtLoad,
        paybackPower: paybackPower,
        debtBalance: debtBalance.round(),
        performance: performance,
        sleep: sleep,
      ),
      lanes: _buildLanes(
        debtLoad: debtLoad,
        paybackPower: paybackPower,
        debtBalance: debtBalance.round(),
        performance: performance,
        sleep: sleep,
        budget: budget,
        spendMap: spendMap,
      ),
      evidence: _buildEvidence(
        performance: performance,
        sleep: sleep,
        budget: budget,
        spendMap: spendMap,
      ),
    );
  }

  List<RecoveryDebtMetric> _buildMetrics({
    required int debtLoad,
    required int paybackPower,
    required int debtBalance,
    required PerformanceCenterSnapshot performance,
    required SleepCommandSnapshot sleep,
  }) {
    return <RecoveryDebtMetric>[
      RecoveryDebtMetric(
        label: 'Debt load',
        value: '$debtLoad',
        unit: '/100',
        status: debtLoad <= 34
            ? 'Light'
            : debtLoad <= 52
            ? 'Building'
            : 'Heavy',
        summary:
            'Debt load estimates how much of today is already leaning on tomorrow instead of being financed by current recovery room.',
        progress: debtLoad / 100,
        accent: const Color(0xFFF97316),
      ),
      RecoveryDebtMetric(
        label: 'Payback power',
        value: '$paybackPower',
        unit: '/100',
        status: paybackPower >= 74
            ? 'Repaying'
            : paybackPower >= 58
            ? 'Recovering'
            : 'Weak payback',
        summary:
            'Payback power shows how strongly the current sleep, fuel, and body energy stack can actually pay down accumulated debt.',
        progress: paybackPower / 100,
        accent: const Color(0xFF22C55E),
      ),
      RecoveryDebtMetric(
        label: 'Debt balance',
        value: '$debtBalance',
        unit: '/100',
        status: debtBalance <= 34
            ? 'Contained'
            : debtBalance <= 52
            ? 'Watch'
            : 'Compounding',
        summary:
            'Debt balance is the operating number that tells whether the day is closing the gap or quietly digging it deeper.',
        progress: debtBalance / 100,
        accent: const Color(0xFF06B6D4),
      ),
      RecoveryDebtMetric(
        label: 'Tomorrow protection',
        value: '${sleep.nextDayProtectionScore}',
        unit: '/100',
        status: sleep.sleepLabel,
        summary:
            'The ledger should get stricter when the next-day protection layer is already exposed, because that means new debt is harder to absorb.',
        progress: sleep.nextDayProtectionScore / 100,
        accent: const Color(0xFF8B5CF6),
      ),
    ];
  }

  List<RecoveryDebtLedgerLane> _buildLanes({
    required int debtLoad,
    required int paybackPower,
    required int debtBalance,
    required PerformanceCenterSnapshot performance,
    required SleepCommandSnapshot sleep,
    required RecoveryBudgetSnapshot budget,
    required StrainSpendMapSnapshot spendMap,
  }) {
    final primeLane = spendMap.lanes.isNotEmpty ? spendMap.lanes.first : null;
    final debtShift = debtBalance <= 34
        ? 'Debt is shrinking'
        : debtBalance <= 52
        ? 'Debt is hanging around'
        : 'Debt is compounding';

    return <RecoveryDebtLedgerLane>[
      RecoveryDebtLedgerLane(
        title: 'Today vs tomorrow ledger',
        debtLabel: debtShift,
        balanceLabel: '$debtBalance/100 live debt balance',
        driverLabel:
            '${performance.todaysTrainingLoad.toStringAsFixed(0)} load • ${budget.commandScore}/100 budget',
        paybackLabel: paybackPower >= 74
            ? 'Current recovery stack is strong enough to pay down what today spent'
            : paybackPower >= 58
            ? 'Some debt can be paid back, but not enough to justify careless extra strain'
            : 'The system is not paying back fast enough yet',
        whyItMatters:
            'This matters because strong output can still be debt-financed if the day is borrowing from tomorrow faster than it can recover.',
        accent: _accentForBalance(debtBalance),
        progress: (100 - debtBalance) / 100,
      ),
      RecoveryDebtLedgerLane(
        title: 'Sleep debt carryover',
        debtLabel: sleep.nextDayProtectionScore >= 74
            ? 'Carryover controlled'
            : 'Carryover exposed',
        balanceLabel:
            '${sleep.sleepScore}/100 sleep system • ${sleep.nextDayProtectionScore}/100 tomorrow protection',
        driverLabel:
            '${performance.wellnessSnapshot.sleepNeed.debtAdjustmentMinutes} min debt pressure',
        paybackLabel: sleep.nextDayProtectionScore >= 74
            ? 'The night still looks capable of repaying stress instead of inheriting more'
            : 'The night is too fragile to absorb more debt cheaply',
        whyItMatters:
            'Sleep is the main repayment engine. If it is compromised, even small extra debts become expensive.',
        accent: _accentForBalance(100 - sleep.nextDayProtectionScore),
        progress: sleep.nextDayProtectionScore / 100,
      ),
      RecoveryDebtLedgerLane(
        title: 'Spend efficiency debt',
        debtLabel: primeLane == null
            ? 'No spend map yet'
            : primeLane.spendLabel,
        balanceLabel:
            '${spendMap.commandScore}/100 spend map • ${budget.commandScore}/100 budget',
        driverLabel: primeLane == null
            ? 'No active lane evidence'
            : primeLane.costLabel,
        paybackLabel: primeLane == null
            ? 'The map needs a stronger day structure before debt can be priced accurately'
            : primeLane.protectionLabel,
        whyItMatters:
            'Debt does not come only from total load. It also comes from spending strain in the wrong places of the day.',
        accent: _accentForBalance(100 - spendMap.commandScore),
        progress: spendMap.commandScore / 100,
      ),
    ];
  }

  List<RecoveryDebtEvidenceRow> _buildEvidence({
    required PerformanceCenterSnapshot performance,
    required SleepCommandSnapshot sleep,
    required RecoveryBudgetSnapshot budget,
    required StrainSpendMapSnapshot spendMap,
  }) {
    return <RecoveryDebtEvidenceRow>[
      RecoveryDebtEvidenceRow(
        label: 'Today load',
        value: performance.todaysTrainingLoad.toStringAsFixed(0),
        source: 'Training + wellness sync',
        contextLabel: '${performance.loadAlignment}/100 alignment',
        accent: const Color(0xFFF97316),
      ),
      RecoveryDebtEvidenceRow(
        label: 'Body energy',
        value: '${performance.bodyEnergy}/100',
        source: 'Performance Lab',
        contextLabel: performance.edgeLabel,
        accent: const Color(0xFF22C55E),
      ),
      RecoveryDebtEvidenceRow(
        label: 'Sleep debt pressure',
        value:
            '${performance.wellnessSnapshot.sleepNeed.debtAdjustmentMinutes} min',
        source: 'Sleep need sync',
        contextLabel: sleep.sleepLabel,
        accent: const Color(0xFF8B5CF6),
      ),
      RecoveryDebtEvidenceRow(
        label: 'Recovery budget',
        value: '${budget.commandScore}/100',
        source: 'Recovery Budget',
        contextLabel: budget.commandLabel,
        accent: const Color(0xFF06B6D4),
      ),
      RecoveryDebtEvidenceRow(
        label: 'Spend efficiency',
        value: '${spendMap.commandScore}/100',
        source: 'Strain Spend Map',
        contextLabel: spendMap.commandLabel,
        accent: const Color(0xFF14B8A6),
      ),
    ];
  }

  int _debtLoad({
    required PerformanceCenterSnapshot performance,
    required SleepCommandSnapshot sleep,
    required RecoveryBudgetSnapshot budget,
    required StrainSpendMapSnapshot spendMap,
  }) {
    final sleepDebtPressure = performance
        .wellnessSnapshot
        .sleepNeed
        .debtAdjustmentMinutes
        .clamp(0, 180);
    return (((100 - budget.commandScore) * 0.32) +
            ((100 - sleep.nextDayProtectionScore) * 0.28) +
            ((100 - spendMap.commandScore) * 0.20) +
            ((sleepDebtPressure / 180) * 100 * 0.20))
        .round()
        .clamp(0, 100);
  }

  int _paybackPower({
    required PerformanceCenterSnapshot performance,
    required SleepCommandSnapshot sleep,
    required RecoveryBudgetSnapshot budget,
  }) {
    return ((performance.bodyEnergy * 0.34) +
            (sleep.nextDayProtectionScore * 0.30) +
            (performance.fuelScore * 0.18) +
            (budget.commandScore * 0.18))
        .round()
        .clamp(0, 100);
  }

  Color _accentForBalance(int debtBalance) {
    if (debtBalance <= 34) {
      return const Color(0xFF22C55E);
    }
    if (debtBalance <= 52) {
      return const Color(0xFF06B6D4);
    }
    return const Color(0xFFF97316);
  }
}
