import 'package:flutter/material.dart';

import '../../models/day_planner_command_models.dart';
import '../../models/payback_planner_models.dart';
import '../../models/recovery_budget_models.dart';
import '../../models/recovery_debt_ledger_models.dart';
import '../../models/scenario_command_models.dart';
import '../../models/user_profile.dart';
import '../day_planner/day_planner_command_service.dart';
import '../scenario/scenario_command_service.dart';
import 'recovery_budget_service.dart';
import 'recovery_debt_ledger_service.dart';

class PaybackPlannerService {
  PaybackPlannerService({
    RecoveryDebtLedgerService? recoveryDebtLedgerService,
    RecoveryBudgetService? recoveryBudgetService,
    DayPlannerCommandService? dayPlannerCommandService,
    ScenarioCommandService? scenarioCommandService,
  }) : _recoveryDebtLedgerService =
           recoveryDebtLedgerService ?? RecoveryDebtLedgerService(),
       _recoveryBudgetService =
           recoveryBudgetService ?? RecoveryBudgetService(),
       _dayPlannerCommandService =
           dayPlannerCommandService ?? DayPlannerCommandService(),
       _scenarioCommandService =
           scenarioCommandService ?? ScenarioCommandService();

  final RecoveryDebtLedgerService _recoveryDebtLedgerService;
  final RecoveryBudgetService _recoveryBudgetService;
  final DayPlannerCommandService _dayPlannerCommandService;
  final ScenarioCommandService _scenarioCommandService;

  Future<PaybackPlannerSnapshot> build({required UserProfile profile}) async {
    final debt = await _recoveryDebtLedgerService.build(profile: profile);
    final budget = await _recoveryBudgetService.build(profile: profile);
    final planner = await _dayPlannerCommandService.build(profile: profile);
    final scenarios = await _scenarioCommandService.build(profile: profile);

    final steps = _buildSteps(
      debt: debt,
      budget: budget,
      planner: planner,
      scenarios: scenarios,
    );
    final topStep = steps.isNotEmpty ? steps.first.progress : 0.0;
    final score =
        ((debt.commandScore * 0.34) +
                (budget.commandScore * 0.24) +
                (planner.plannerScore * 0.20) +
                (scenarios.scenarioScore * 0.12) +
                (topStep * 100 * 0.10))
            .round()
            .clamp(0, 100);

    return PaybackPlannerSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Payback Plan Ready'
          : score >= 68
          ? 'Payback Plan Active'
          : 'Payback Plan Needed',
      commandSummary:
          'This layer is stronger than a normal advice card because it turns recovery debt into a concrete repayment plan across today, tonight, and tomorrow.',
      metrics: _buildMetrics(
        debt: debt,
        budget: budget,
        planner: planner,
        scenarios: scenarios,
        topStep: topStep,
      ),
      steps: steps,
      evidence: _buildEvidence(
        debt: debt,
        budget: budget,
        planner: planner,
        scenarios: scenarios,
      ),
    );
  }

  List<PaybackPlannerMetric> _buildMetrics({
    required RecoveryDebtLedgerSnapshot debt,
    required RecoveryBudgetSnapshot budget,
    required DayPlannerCommandSnapshot planner,
    required ScenarioCommandSnapshot scenarios,
    required double topStep,
  }) {
    return <PaybackPlannerMetric>[
      PaybackPlannerMetric(
        label: 'Repayment strength',
        value: '${(topStep * 100).round()}',
        unit: '/100',
        status: topStep >= 0.76
            ? 'Actionable'
            : topStep >= 0.58
            ? 'Usable'
            : 'Weak',
        summary:
            'A stronger planner should not only diagnose debt, but offer a repayment step with enough leverage to matter.',
        progress: topStep,
        accent: const Color(0xFF22C55E),
      ),
      PaybackPlannerMetric(
        label: 'Debt pressure',
        value: '${100 - debt.commandScore}',
        unit: '/100',
        status: debt.commandLabel,
        summary:
            'The payback plan should get more specific as debt pressure rises and room for improvisation falls.',
        progress: ((100 - debt.commandScore) / 100).clamp(0.0, 1.0),
        accent: const Color(0xFFF97316),
      ),
      PaybackPlannerMetric(
        label: 'Budget support',
        value: '${budget.commandScore}',
        unit: '/100',
        status: budget.commandLabel,
        summary:
            'Repayment needs enough real recovery room to work; otherwise the plan must focus on stopping further debt first.',
        progress: budget.commandScore / 100,
        accent: const Color(0xFF06B6D4),
      ),
      PaybackPlannerMetric(
        label: 'Scenario fit',
        value: '${scenarios.scenarioScore}',
        unit: '/100',
        status: scenarios.scenarioLabel,
        summary:
            'The best repayment plan often depends on context, so the planner should reuse scenario logic instead of ignoring it.',
        progress: scenarios.scenarioScore / 100,
        accent: const Color(0xFF8B5CF6),
      ),
    ];
  }

  List<PaybackPlannerStep> _buildSteps({
    required RecoveryDebtLedgerSnapshot debt,
    required RecoveryBudgetSnapshot budget,
    required DayPlannerCommandSnapshot planner,
    required ScenarioCommandSnapshot scenarios,
  }) {
    final tomorrowScenario = scenarios.scenarios.isNotEmpty
        ? scenarios.scenarios.first
        : null;
    final debtRising = debt.commandScore < 70;
    final budgetThin = budget.commandScore < 70;

    return <PaybackPlannerStep>[
      PaybackPlannerStep(
        title: 'Today compression',
        windowLabel: 'Remaining day',
        actionLabel: debtRising
            ? 'Cut one non-essential high-cost block'
            : 'Keep the day narrow and avoid stacking extra load',
        debtImpactLabel: debtRising
            ? 'Stops the ledger from compounding further today'
            : 'Prevents stable debt from turning into new debt',
        guardrailLabel: budgetThin
            ? 'Do not spend the remaining budget on low-return work'
            : 'Spend only where the strain map still shows clean return',
        whyItMatters:
            'The fastest way to repay debt is often to stop adding more before trying to recover harder.',
        accent: const Color(0xFFF97316),
        progress: debtRising ? 0.82 : 0.68,
      ),
      PaybackPlannerStep(
        title: 'Tonight repayment anchor',
        windowLabel: 'Evening and sleep',
        actionLabel: debt.commandScore < 70
            ? 'Protect sleep first and close the night earlier'
            : 'Use the night to lock in actual payback instead of leak management',
        debtImpactLabel:
            'Sleep is the highest-capacity repayment window in the whole system',
        guardrailLabel:
            'Do not trade night protection for more output if the debt lane is still rising',
        whyItMatters:
            'A repayment plan that ignores the night is only moving debt around, not actually paying it down.',
        accent: const Color(0xFF8B5CF6),
        progress: budgetThin ? 0.86 : 0.74,
      ),
      PaybackPlannerStep(
        title: 'Tomorrow first win',
        windowLabel: 'Morning anchor',
        actionLabel: tomorrowScenario == null
            ? 'Start with the cheapest stabilizing win tomorrow morning'
            : 'Open tomorrow through ${tomorrowScenario.title}',
        debtImpactLabel: tomorrowScenario == null
            ? 'Build a low-cost recovery gain before any new pressure'
            : tomorrowScenario.forecastEffect,
        guardrailLabel: planner.timeline.isNotEmpty
            ? planner.timeline.first.protectionNote
            : 'Do not let tomorrow inherit reactive drift as its first move',
        whyItMatters:
            'Repayment becomes real only when the next day starts in a way that does not recreate the same debt immediately.',
        accent: const Color(0xFF22C55E),
        progress: scenarios.scenarioScore >= 70 ? 0.78 : 0.64,
      ),
    ];
  }

  List<PaybackPlannerEvidenceRow> _buildEvidence({
    required RecoveryDebtLedgerSnapshot debt,
    required RecoveryBudgetSnapshot budget,
    required DayPlannerCommandSnapshot planner,
    required ScenarioCommandSnapshot scenarios,
  }) {
    return <PaybackPlannerEvidenceRow>[
      PaybackPlannerEvidenceRow(
        label: 'Debt ledger',
        value: '${debt.commandScore}/100',
        source: 'Recovery Debt Ledger',
        contextLabel: debt.commandLabel,
        accent: const Color(0xFFF97316),
      ),
      PaybackPlannerEvidenceRow(
        label: 'Recovery budget',
        value: '${budget.commandScore}/100',
        source: 'Recovery Budget',
        contextLabel: budget.commandLabel,
        accent: const Color(0xFF06B6D4),
      ),
      PaybackPlannerEvidenceRow(
        label: 'Day plan',
        value: '${planner.plannerScore}/100',
        source: 'Day Planner',
        contextLabel: '${planner.timeline.length} active blocks',
        accent: const Color(0xFF22C55E),
      ),
      PaybackPlannerEvidenceRow(
        label: 'Scenario context',
        value: '${scenarios.scenarioScore}/100',
        source: 'Scenario Planner',
        contextLabel: scenarios.scenarioLabel,
        accent: const Color(0xFF8B5CF6),
      ),
    ];
  }
}
