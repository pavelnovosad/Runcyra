import 'package:flutter/material.dart';

import '../../models/action_window_models.dart';
import '../../models/data_truth_models.dart';
import '../../models/recovery_budget_models.dart';
import '../../models/revalidation_cascade_models.dart';
import '../../models/revalidation_trigger_map_models.dart';
import '../../models/trust_arbitration_models.dart';
import '../../models/user_profile.dart';
import '../truth/data_truth_service.dart';
import 'action_window_service.dart';
import 'recovery_budget_service.dart';
import 'revalidation_trigger_map_service.dart';
import 'trust_arbitration_service.dart';

class RevalidationCascadeService {
  RevalidationCascadeService({
    RevalidationTriggerMapService? revalidationTriggerMapService,
    DataTruthService? dataTruthService,
    TrustArbitrationService? trustArbitrationService,
    ActionWindowService? actionWindowService,
    RecoveryBudgetService? recoveryBudgetService,
  }) : _revalidationTriggerMapService =
           revalidationTriggerMapService ?? RevalidationTriggerMapService(),
       _dataTruthService = dataTruthService ?? DataTruthService(),
       _trustArbitrationService =
           trustArbitrationService ?? TrustArbitrationService(),
       _actionWindowService = actionWindowService ?? ActionWindowService(),
       _recoveryBudgetService =
           recoveryBudgetService ?? RecoveryBudgetService();

  final RevalidationTriggerMapService _revalidationTriggerMapService;
  final DataTruthService _dataTruthService;
  final TrustArbitrationService _trustArbitrationService;
  final ActionWindowService _actionWindowService;
  final RecoveryBudgetService _recoveryBudgetService;

  Future<RevalidationCascadeSnapshot> build({
    required UserProfile profile,
  }) async {
    final triggerMap = await _revalidationTriggerMapService.build(
      profile: profile,
    );
    final truth = await _dataTruthService.build(profile: profile);
    final trust = await _trustArbitrationService.build(profile: profile);
    final actionWindow = await _actionWindowService.build(profile: profile);
    final recoveryBudget = await _recoveryBudgetService.build(profile: profile);

    final topTriggerScore = triggerMap.lanes.isEmpty
        ? triggerMap.commandScore
        : (triggerMap.lanes.first.progress * 100).round();
    final clarity = _cascadeClarity(
      triggerMap: triggerMap,
      truth: truth,
      trust: trust,
    );
    final budgetSensitivity = _budgetSensitivity(
      recoveryBudget: recoveryBudget,
      actionWindow: actionWindow,
    );
    final score =
        ((clarity * 0.34) +
                (truth.commandScore * 0.20) +
                (trust.commandScore * 0.18) +
                (actionWindow.commandScore * 0.14) +
                ((100 - budgetSensitivity) * 0.14))
            .round()
            .clamp(0, 100);

    final steps = _buildSteps(
      triggerMap: triggerMap,
      truth: truth,
      trust: trust,
      actionWindow: actionWindow,
      recoveryBudget: recoveryBudget,
    );

    return RevalidationCascadeSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Cascade Ready'
          : score >= 68
          ? 'Cascade Usable'
          : 'Cascade Fragile',
      commandSummary:
          'This layer is stronger than a normal refresh flow because it shows which decision layers should be recomputed first after a real trigger fires, so the app refreshes fast without pretending everything changed equally.',
      metrics: <RevalidationCascadeMetric>[
        RevalidationCascadeMetric(
          label: 'Cascade clarity',
          value: '$clarity',
          unit: '/100',
          status: clarity >= 76
              ? 'Order clear'
              : clarity >= 60
              ? 'Mostly clear'
              : 'Tight stack',
          summary:
              'Shows whether the refresh order is obvious or whether multiple layers are competing for first position.',
          progress: clarity / 100,
          accent: const Color(0xFF22C55E),
        ),
        RevalidationCascadeMetric(
          label: 'Top trigger weight',
          value: '$topTriggerScore',
          unit: '/100',
          status: topTriggerScore >= 76
              ? 'Dominant trigger'
              : topTriggerScore >= 60
              ? 'Leading trigger'
              : 'Distributed triggers',
          summary:
              'A stronger top trigger makes the cascade faster because the system knows what changed first.',
          progress: topTriggerScore / 100,
          accent: const Color(0xFFEF4444),
        ),
        RevalidationCascadeMetric(
          label: 'Truth-first priority',
          value: '${truth.commandScore}',
          unit: '/100',
          status: truth.commandScore >= 76
              ? 'Stable truth base'
              : truth.commandScore >= 60
              ? 'Guarded truth'
              : 'Truth first',
          summary:
              'The weaker the physiology floor, the earlier the truth layer must be refreshed before anything downstream can be trusted.',
          progress: truth.commandScore / 100,
          accent: const Color(0xFF38BDF8),
        ),
        RevalidationCascadeMetric(
          label: 'Budget sensitivity',
          value: '$budgetSensitivity',
          unit: '/100',
          status: budgetSensitivity >= 76
              ? 'Dose-sensitive'
              : budgetSensitivity >= 60
              ? 'Some sensitivity'
              : 'Stable budget',
          summary:
              'If recovery budget is tight, the cascade must recut dose and protection earlier instead of leaving that for the end.',
          progress: budgetSensitivity / 100,
          accent: const Color(0xFFF59E0B),
        ),
      ],
      steps: steps,
      evidence: _buildEvidence(
        triggerMap: triggerMap,
        truth: truth,
        trust: trust,
        actionWindow: actionWindow,
        recoveryBudget: recoveryBudget,
      ),
    );
  }

  List<RevalidationCascadeStep> _buildSteps({
    required RevalidationTriggerMapSnapshot triggerMap,
    required DataTruthSnapshot truth,
    required TrustArbitrationSnapshot trust,
    required ActionWindowSnapshot actionWindow,
    required RecoveryBudgetSnapshot recoveryBudget,
  }) {
    final topTrigger = triggerMap.lanes.isNotEmpty
        ? triggerMap.lanes.first
        : null;
    final truthFirst =
        truth.commandScore < 70 ||
        (topTrigger?.title.toLowerCase().contains('sync') ?? false);
    final trustSecond =
        trust.commandScore < 76 ||
        (topTrigger?.title.toLowerCase().contains('check-in') ?? false);
    final budgetEarly =
        recoveryBudget.commandScore < 70 || actionWindow.commandScore < 68;

    final unordered = <RevalidationCascadeStep>[
      RevalidationCascadeStep(
        order: 0,
        title: 'Refresh source evidence',
        stageLabel: truthFirst ? 'Stage #1' : 'Early stage',
        sourceLabel:
            '${truth.commandScore}/100 truth • ${topTrigger?.title ?? 'No top trigger'}',
        refreshLabel:
            'Recompute the raw signal floor first if the trigger came from sync, sparse physiology, or weak truth support.',
        actionLabel: truthFirst
            ? 'Refresh data truth and live synced inputs before touching trust or action logic.'
            : 'Keep truth refresh near the front so the next layers do not recalc on stale physiology.',
        whyItMatters:
            'A premium refresh should start from what really changed in the evidence base, not from the prettiest downstream score.',
        accent: const Color(0xFF38BDF8),
        progress: truthFirst ? 0.96 : 0.72,
      ),
      RevalidationCascadeStep(
        order: 0,
        title: 'Rebalance signal trust',
        stageLabel: trustSecond ? 'Stage #2' : 'Middle stage',
        sourceLabel:
            '${trust.commandScore}/100 trust • ${topTrigger?.sourceLabel ?? 'No trigger context'}',
        refreshLabel:
            'Once the new evidence lands, rerank which stack deserves the most decision weight now.',
        actionLabel: trustSecond
            ? 'Recompute trust order immediately after the source refresh so the wrong stack does not keep leading.'
            : 'Trust can follow right after the first source layer without being forced to lead the cascade.',
        whyItMatters:
            'The app should not only ingest new data. It should also decide which layer now deserves the final say.',
        accent: const Color(0xFF22C55E),
        progress: trustSecond ? 0.88 : 0.68,
      ),
      RevalidationCascadeStep(
        order: 0,
        title: 'Reopen timing window',
        stageLabel: budgetEarly ? 'Stage #3' : 'Late-middle stage',
        sourceLabel:
            '${actionWindow.commandScore}/100 action window • ${topTrigger?.triggerLabel ?? 'No trigger lead'}',
        refreshLabel:
            'After trust is reranked, the system should recalc whether the move still deserves execution now, later, or not yet.',
        actionLabel:
            'Refresh the action window next so the user gets a new timing answer instead of an orphaned old window.',
        whyItMatters:
            'Most apps stop at new scores. A better one refreshes the actual timing decision the user needs next.',
        accent: const Color(0xFF8B5CF6),
        progress: budgetEarly ? 0.74 : 0.82,
      ),
      RevalidationCascadeStep(
        order: 0,
        title: 'Recut dose and protection',
        stageLabel: budgetEarly
            ? 'Stage #4 but high sensitivity'
            : 'Final stage',
        sourceLabel:
            '${recoveryBudget.commandScore}/100 recovery budget • ${actionWindow.commandScore}/100 timing',
        refreshLabel:
            'Only after the new truth, trust, and timing are clear should the system reshape intervention size and protection cost.',
        actionLabel: budgetEarly
            ? 'Shrink or guard the move quickly if recovery budget is already tight after the refresh.'
            : 'Finalize dose and protection once the upper layers are stable again.',
        whyItMatters:
            'This keeps the cascade operational: not only what changed, but how the final move should be resized to fit real capacity.',
        accent: const Color(0xFFF59E0B),
        progress: budgetEarly ? 0.78 : 0.64,
      ),
    ];

    unordered.sort((a, b) => b.progress.compareTo(a.progress));
    return <RevalidationCascadeStep>[
      for (var i = 0; i < unordered.length; i++)
        RevalidationCascadeStep(
          order: i + 1,
          title: unordered[i].title,
          stageLabel: 'Stage #${i + 1}',
          sourceLabel: unordered[i].sourceLabel,
          refreshLabel: unordered[i].refreshLabel,
          actionLabel: unordered[i].actionLabel,
          whyItMatters: unordered[i].whyItMatters,
          accent: unordered[i].accent,
          progress: unordered[i].progress,
        ),
    ];
  }

  List<RevalidationCascadeEvidenceRow> _buildEvidence({
    required RevalidationTriggerMapSnapshot triggerMap,
    required DataTruthSnapshot truth,
    required TrustArbitrationSnapshot trust,
    required ActionWindowSnapshot actionWindow,
    required RecoveryBudgetSnapshot recoveryBudget,
  }) {
    return <RevalidationCascadeEvidenceRow>[
      RevalidationCascadeEvidenceRow(
        label: 'Top invalidator',
        value: triggerMap.lanes.isNotEmpty
            ? triggerMap.lanes.first.triggerLabel
            : '${triggerMap.commandScore}/100',
        source: 'Revalidation Trigger Map',
        contextLabel:
            'Defines which real-world change should fire the refresh cascade first.',
        accent: const Color(0xFFEF4444),
      ),
      RevalidationCascadeEvidenceRow(
        label: 'Truth floor',
        value: '${truth.commandScore}/100',
        source: 'Data Truth',
        contextLabel:
            'If truth is thin, the cascade should begin closer to raw evidence and stay conservative downstream.',
        accent: const Color(0xFF38BDF8),
      ),
      RevalidationCascadeEvidenceRow(
        label: 'Trust stack',
        value: trust.ranks.isNotEmpty
            ? trust.ranks.first.trustLabel
            : '${trust.commandScore}/100',
        source: 'Trust Arbitration',
        contextLabel:
            'Shows whether refreshed evidence will likely cause the decision leader to change.',
        accent: const Color(0xFF22C55E),
      ),
      RevalidationCascadeEvidenceRow(
        label: 'Timing layer',
        value: actionWindow.windows.isNotEmpty
            ? actionWindow.windows.first.windowLabel
            : '${actionWindow.commandScore}/100',
        source: 'Action Window',
        contextLabel:
            'This defines whether a refresh should only update scores or also reopen the timing decision immediately.',
        accent: const Color(0xFF8B5CF6),
      ),
      RevalidationCascadeEvidenceRow(
        label: 'Capacity layer',
        value: recoveryBudget.lanes.isNotEmpty
            ? recoveryBudget.lanes.first.budgetLabel
            : '${recoveryBudget.commandScore}/100',
        source: 'Recovery Budget',
        contextLabel:
            'Determines whether the refreshed plan also needs an early cut to intervention size and protection load.',
        accent: const Color(0xFFF59E0B),
      ),
    ];
  }

  int _cascadeClarity({
    required RevalidationTriggerMapSnapshot triggerMap,
    required DataTruthSnapshot truth,
    required TrustArbitrationSnapshot trust,
  }) {
    final top = triggerMap.lanes.isEmpty
        ? 0
        : (triggerMap.lanes.first.progress * 100).round();
    final second = triggerMap.lanes.length < 2
        ? 0
        : (triggerMap.lanes[1].progress * 100).round();
    final spread = (top - second).clamp(0, 100);
    return ((spread * 0.44) +
            (truth.commandScore * 0.28) +
            (trust.commandScore * 0.28))
        .round()
        .clamp(0, 100);
  }

  int _budgetSensitivity({
    required RecoveryBudgetSnapshot recoveryBudget,
    required ActionWindowSnapshot actionWindow,
  }) {
    return (((100 - recoveryBudget.commandScore) * 0.62) +
            ((100 - actionWindow.commandScore) * 0.38))
        .round()
        .clamp(0, 100);
  }
}
