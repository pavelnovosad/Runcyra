import 'package:flutter/material.dart';

import '../../models/action_window_models.dart';
import '../../models/data_truth_models.dart';
import '../../models/recovery_budget_models.dart';
import '../../models/revalidation_cascade_models.dart';
import '../../models/revalidation_payload_models.dart';
import '../../models/revalidation_trigger_map_models.dart';
import '../../models/user_profile.dart';
import '../truth/data_truth_service.dart';
import 'action_window_service.dart';
import 'recovery_budget_service.dart';
import 'revalidation_cascade_service.dart';
import 'revalidation_trigger_map_service.dart';

class RevalidationPayloadService {
  RevalidationPayloadService({
    RevalidationCascadeService? revalidationCascadeService,
    RevalidationTriggerMapService? revalidationTriggerMapService,
    DataTruthService? dataTruthService,
    ActionWindowService? actionWindowService,
    RecoveryBudgetService? recoveryBudgetService,
  }) : _revalidationCascadeService =
           revalidationCascadeService ?? RevalidationCascadeService(),
       _revalidationTriggerMapService =
           revalidationTriggerMapService ?? RevalidationTriggerMapService(),
       _dataTruthService = dataTruthService ?? DataTruthService(),
       _actionWindowService = actionWindowService ?? ActionWindowService(),
       _recoveryBudgetService =
           recoveryBudgetService ?? RecoveryBudgetService();

  final RevalidationCascadeService _revalidationCascadeService;
  final RevalidationTriggerMapService _revalidationTriggerMapService;
  final DataTruthService _dataTruthService;
  final ActionWindowService _actionWindowService;
  final RecoveryBudgetService _recoveryBudgetService;

  Future<RevalidationPayloadSnapshot> build({
    required UserProfile profile,
  }) async {
    final cascade = await _revalidationCascadeService.build(profile: profile);
    final triggerMap = await _revalidationTriggerMapService.build(
      profile: profile,
    );
    final truth = await _dataTruthService.build(profile: profile);
    final actionWindow = await _actionWindowService.build(profile: profile);
    final recoveryBudget = await _recoveryBudgetService.build(profile: profile);

    final scopeIntensity = _scopeIntensity(
      cascade: cascade,
      triggerMap: triggerMap,
      truth: truth,
    );
    final timingSensitivity = _timingSensitivity(
      actionWindow: actionWindow,
      recoveryBudget: recoveryBudget,
    );
    final selectiveRefreshPower = _selectiveRefreshPower(
      truth: truth,
      cascade: cascade,
      triggerMap: triggerMap,
    );
    final score =
        ((scopeIntensity * 0.28) +
                ((100 - timingSensitivity) * 0.18) +
                (selectiveRefreshPower * 0.32) +
                (truth.commandScore * 0.12) +
                (cascade.commandScore * 0.10))
            .round()
            .clamp(0, 100);

    return RevalidationPayloadSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Payload Precise'
          : score >= 68
          ? 'Payload Scoped'
          : 'Payload Heavy',
      commandSummary:
          'This layer is stronger than a normal refresh because it decides how much of the decision stack really needs to be rebuilt after a valid trigger instead of blindly recomputing everything.',
      metrics: <RevalidationPayloadMetric>[
        RevalidationPayloadMetric(
          label: 'Scope intensity',
          value: '$scopeIntensity',
          unit: '/100',
          status: scopeIntensity >= 76
              ? 'Deep impact'
              : scopeIntensity >= 60
              ? 'Meaningful impact'
              : 'Narrow impact',
          summary:
              'Shows how deeply the fired trigger should propagate through the decision stack.',
          progress: scopeIntensity / 100,
          accent: const Color(0xFFEF4444),
        ),
        RevalidationPayloadMetric(
          label: 'Selective refresh power',
          value: '$selectiveRefreshPower',
          unit: '/100',
          status: selectiveRefreshPower >= 76
              ? 'Highly selective'
              : selectiveRefreshPower >= 60
              ? 'Scoped'
              : 'Broad rebuild',
          summary:
              'Measures how confidently the system can rebuild only the layers that really changed.',
          progress: selectiveRefreshPower / 100,
          accent: const Color(0xFF22C55E),
        ),
        RevalidationPayloadMetric(
          label: 'Timing sensitivity',
          value: '$timingSensitivity',
          unit: '/100',
          status: timingSensitivity >= 76
              ? 'Window fragile'
              : timingSensitivity >= 60
              ? 'Window watch'
              : 'Window stable',
          summary:
              'If timing is fragile, payload size must be constrained so the refresh does not over-upgrade certainty.',
          progress: timingSensitivity / 100,
          accent: const Color(0xFF8B5CF6),
        ),
        RevalidationPayloadMetric(
          label: 'Truth support',
          value: '${truth.commandScore}',
          unit: '/100',
          status: truth.commandLabel,
          summary:
              'The stronger the truth floor, the more confidently the app can keep the payload narrow and avoid unnecessary rebuilds.',
          progress: truth.commandScore / 100,
          accent: const Color(0xFF38BDF8),
        ),
      ],
      lanes: _buildLanes(
        cascade: cascade,
        triggerMap: triggerMap,
        truth: truth,
        actionWindow: actionWindow,
        recoveryBudget: recoveryBudget,
      ),
      evidence: _buildEvidence(
        cascade: cascade,
        triggerMap: triggerMap,
        truth: truth,
        actionWindow: actionWindow,
        recoveryBudget: recoveryBudget,
      ),
    );
  }

  List<RevalidationPayloadLane> _buildLanes({
    required RevalidationCascadeSnapshot cascade,
    required RevalidationTriggerMapSnapshot triggerMap,
    required DataTruthSnapshot truth,
    required ActionWindowSnapshot actionWindow,
    required RecoveryBudgetSnapshot recoveryBudget,
  }) {
    final topTrigger = triggerMap.lanes.isNotEmpty
        ? triggerMap.lanes.first
        : null;
    final topCascade = cascade.steps.isNotEmpty ? cascade.steps.first : null;
    final narrowScope =
        truth.commandScore >= 74 &&
        triggerMap.commandScore >= 72 &&
        cascade.commandScore >= 72;
    final mediumScope = truth.commandScore >= 60 && cascade.commandScore >= 60;
    final timingFragile = actionWindow.commandScore < 68;
    final budgetFragile = recoveryBudget.commandScore < 68;

    final lanes = <RevalidationPayloadLane>[
      RevalidationPayloadLane(
        title: 'Minimal scoped refresh',
        payloadLabel: narrowScope
            ? 'Light payload'
            : 'Only when truth is strong',
        scopeLabel:
            '${truth.commandScore}/100 truth • ${triggerMap.commandScore}/100 trigger map',
        triggerLabel:
            topTrigger?.triggerLabel ?? 'No dominant invalidator detected',
        refreshLabel:
            'Rebuild only the trigger-touched source layer and its first downstream dependency.',
        actionLabel: narrowScope
            ? 'Keep the refresh narrow: update the affected evidence, rerank trust, and stop if timing and budget stay stable.'
            : 'Do not force a light payload unless the truth and trigger layers are clearly stable enough.',
        whyItMatters:
            'A better app should know when a trigger changed only one slice of reality and avoid pretending the whole operating system moved.',
        accent: const Color(0xFF22C55E),
        progress: narrowScope ? 0.88 : 0.52,
      ),
      RevalidationPayloadLane(
        title: 'Focused stack refresh',
        payloadLabel: mediumScope ? 'Focused payload' : 'Conditional payload',
        scopeLabel:
            '${cascade.commandScore}/100 cascade • ${actionWindow.commandScore}/100 window',
        triggerLabel:
            topCascade?.title ?? 'Cascade order not yet strongly defined',
        refreshLabel:
            'Refresh the source evidence, trust order, and timing layer, but keep dose and protection gated until the new window is clear.',
        actionLabel: mediumScope
            ? 'Use this as the default payload when the trigger is real but not system-wide.'
            : 'Only escalate to a focused stack refresh once the cascade order stops competing.',
        whyItMatters:
            'This is the operating sweet spot between a trivial refresh and a full rebuild.',
        accent: const Color(0xFF8B5CF6),
        progress: mediumScope ? 0.78 : 0.56,
      ),
      RevalidationPayloadLane(
        title: 'Full stack rebuild',
        payloadLabel: timingFragile || budgetFragile
            ? 'Heavy payload justified'
            : 'Reserve for major drift',
        scopeLabel:
            '${recoveryBudget.commandScore}/100 budget • ${actionWindow.commandScore}/100 timing',
        triggerLabel: timingFragile || budgetFragile
            ? 'Timing or capacity became too fragile to trust a partial refresh'
            : 'No current need for full-stack rebuild',
        refreshLabel:
            'Recompute the full decision stack only when the trigger breaks timing integrity or pushes capacity into a fragile zone.',
        actionLabel: timingFragile || budgetFragile
            ? 'Run a full rebuild because a narrow refresh would understate how much the active recommendation should change.'
            : 'Keep this path reserved for larger regime changes instead of overusing it.',
        whyItMatters:
            'Full refreshes should be rare and justified by real data pressure, not used as a lazy default.',
        accent: const Color(0xFFEF4444),
        progress: timingFragile || budgetFragile ? 0.82 : 0.40,
      ),
    ];

    lanes.sort((a, b) => b.progress.compareTo(a.progress));
    return lanes;
  }

  List<RevalidationPayloadEvidenceRow> _buildEvidence({
    required RevalidationCascadeSnapshot cascade,
    required RevalidationTriggerMapSnapshot triggerMap,
    required DataTruthSnapshot truth,
    required ActionWindowSnapshot actionWindow,
    required RecoveryBudgetSnapshot recoveryBudget,
  }) {
    return <RevalidationPayloadEvidenceRow>[
      RevalidationPayloadEvidenceRow(
        label: 'Cascade order',
        value: cascade.steps.isNotEmpty
            ? cascade.steps.first.title
            : '${cascade.commandScore}/100',
        source: 'Revalidation Cascade',
        contextLabel:
            'The clearer the cascade leader, the smaller and faster the payload can stay.',
        accent: const Color(0xFF22C55E),
      ),
      RevalidationPayloadEvidenceRow(
        label: 'Top invalidator',
        value: triggerMap.lanes.isNotEmpty
            ? triggerMap.lanes.first.triggerLabel
            : '${triggerMap.commandScore}/100',
        source: 'Revalidation Trigger Map',
        contextLabel:
            'Defines whether the trigger is local enough for a narrow refresh or broad enough to justify a deeper rebuild.',
        accent: const Color(0xFFEF4444),
      ),
      RevalidationPayloadEvidenceRow(
        label: 'Truth floor',
        value: '${truth.commandScore}/100',
        source: 'Data Truth',
        contextLabel:
            'Strong truth support lets the payload stay selective instead of widening out of caution.',
        accent: const Color(0xFF38BDF8),
      ),
      RevalidationPayloadEvidenceRow(
        label: 'Timing integrity',
        value: actionWindow.windows.isNotEmpty
            ? actionWindow.windows.first.windowLabel
            : '${actionWindow.commandScore}/100',
        source: 'Action Window',
        contextLabel:
            'Fragile timing pushes the payload wider because timing must be reopened before downstream confidence can be trusted.',
        accent: const Color(0xFF8B5CF6),
      ),
      RevalidationPayloadEvidenceRow(
        label: 'Capacity integrity',
        value: recoveryBudget.lanes.isNotEmpty
            ? recoveryBudget.lanes.first.budgetLabel
            : '${recoveryBudget.commandScore}/100',
        source: 'Recovery Budget',
        contextLabel:
            'Tight recovery budget forces a larger payload when the active move may need to be materially downsized.',
        accent: const Color(0xFFF59E0B),
      ),
    ];
  }

  int _scopeIntensity({
    required RevalidationCascadeSnapshot cascade,
    required RevalidationTriggerMapSnapshot triggerMap,
    required DataTruthSnapshot truth,
  }) {
    final triggerLead = triggerMap.lanes.isNotEmpty
        ? (triggerMap.lanes.first.progress * 100).round()
        : triggerMap.commandScore;
    return (((100 - truth.commandScore) * 0.24) +
            (triggerLead * 0.34) +
            ((100 - cascade.commandScore) * 0.18) +
            (cascade.commandScore * 0.24))
        .round()
        .clamp(0, 100);
  }

  int _timingSensitivity({
    required ActionWindowSnapshot actionWindow,
    required RecoveryBudgetSnapshot recoveryBudget,
  }) {
    return (((100 - actionWindow.commandScore) * 0.58) +
            ((100 - recoveryBudget.commandScore) * 0.42))
        .round()
        .clamp(0, 100);
  }

  int _selectiveRefreshPower({
    required DataTruthSnapshot truth,
    required RevalidationCascadeSnapshot cascade,
    required RevalidationTriggerMapSnapshot triggerMap,
  }) {
    final spread = triggerMap.lanes.length >= 2
        ? (((triggerMap.lanes.first.progress - triggerMap.lanes[1].progress) *
                      100)
                  .round())
              .clamp(0, 100)
        : truth.commandScore;
    return ((truth.commandScore * 0.38) +
            (cascade.commandScore * 0.34) +
            (spread * 0.28))
        .round()
        .clamp(0, 100);
  }
}
