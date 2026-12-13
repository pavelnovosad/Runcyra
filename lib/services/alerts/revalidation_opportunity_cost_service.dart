import 'package:flutter/material.dart';

import '../../models/action_window_models.dart';
import '../../models/data_truth_models.dart';
import '../../models/revalidation_deferral_models.dart';
import '../../models/revalidation_opportunity_cost_models.dart';
import '../../models/revalidation_roi_models.dart';
import '../../models/revalidation_trigger_map_models.dart';
import '../../models/user_profile.dart';
import '../truth/data_truth_service.dart';
import 'action_window_service.dart';
import 'revalidation_deferral_service.dart';
import 'revalidation_roi_service.dart';
import 'revalidation_trigger_map_service.dart';

class RevalidationOpportunityCostService {
  RevalidationOpportunityCostService({
    RevalidationDeferralService? revalidationDeferralService,
    RevalidationRoiService? revalidationRoiService,
    RevalidationTriggerMapService? revalidationTriggerMapService,
    ActionWindowService? actionWindowService,
    DataTruthService? dataTruthService,
  }) : _revalidationDeferralService =
           revalidationDeferralService ?? RevalidationDeferralService(),
       _revalidationRoiService =
           revalidationRoiService ?? RevalidationRoiService(),
       _revalidationTriggerMapService =
           revalidationTriggerMapService ?? RevalidationTriggerMapService(),
       _actionWindowService = actionWindowService ?? ActionWindowService(),
       _dataTruthService = dataTruthService ?? DataTruthService();

  final RevalidationDeferralService _revalidationDeferralService;
  final RevalidationRoiService _revalidationRoiService;
  final RevalidationTriggerMapService _revalidationTriggerMapService;
  final ActionWindowService _actionWindowService;
  final DataTruthService _dataTruthService;

  Future<RevalidationOpportunityCostSnapshot> build({
    required UserProfile profile,
  }) async {
    final deferral = await _revalidationDeferralService.build(profile: profile);
    final roi = await _revalidationRoiService.build(profile: profile);
    final triggerMap = await _revalidationTriggerMapService.build(
      profile: profile,
    );
    final actionWindow = await _actionWindowService.build(profile: profile);
    final truth = await _dataTruthService.build(profile: profile);

    final waitingCost = _waitingCost(
      deferral: deferral,
      roi: roi,
      triggerMap: triggerMap,
    );
    final earlyRefreshCost = _earlyRefreshCost(
      deferral: deferral,
      roi: roi,
      truth: truth,
    );
    final imbalance = (waitingCost - earlyRefreshCost).abs().clamp(0, 100);
    final score =
        (((100 - imbalance) * 0.34) +
                ((100 - waitingCost) * 0.18) +
                ((100 - earlyRefreshCost) * 0.18) +
                (actionWindow.commandScore * 0.14) +
                (truth.commandScore * 0.16))
            .round()
            .clamp(0, 100);

    return RevalidationOpportunityCostSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Cost Balance Clear'
          : score >= 68
          ? 'Cost Balance Usable'
          : 'Cost Balance Fragile',
      commandSummary:
          'This layer is stronger than a normal delay decision because it prices both sides of the tradeoff: the cost of waiting too long and the cost of refreshing too early.',
      metrics: <RevalidationOpportunityCostMetric>[
        RevalidationOpportunityCostMetric(
          label: 'Waiting cost',
          value: '$waitingCost',
          unit: '/100',
          status: waitingCost >= 76
              ? 'Delay expensive'
              : waitingCost >= 60
              ? 'Delay costly'
              : 'Delay manageable',
          summary:
              'Shows how much value is likely to leak if the refresh is postponed too long.',
          progress: waitingCost / 100,
          accent: const Color(0xFFEF4444),
        ),
        RevalidationOpportunityCostMetric(
          label: 'Early refresh cost',
          value: '$earlyRefreshCost',
          unit: '/100',
          status: earlyRefreshCost >= 76
              ? 'Early refresh expensive'
              : earlyRefreshCost >= 60
              ? 'Refresh somewhat costly'
              : 'Refresh efficient',
          summary:
              'Shows how much decision effort gets wasted if the refresh happens before enough new evidence has accumulated.',
          progress: earlyRefreshCost / 100,
          accent: const Color(0xFF8B5CF6),
        ),
        RevalidationOpportunityCostMetric(
          label: 'Cost imbalance',
          value: '$imbalance',
          unit: '/100',
          status: imbalance <= 22
              ? 'Balanced'
              : imbalance <= 40
              ? 'Leaning'
              : 'One-sided',
          summary:
              'A low imbalance means either choice is relatively safe. A high imbalance means one side is clearly more expensive.',
          progress: imbalance / 100,
          accent: const Color(0xFFF59E0B),
        ),
        RevalidationOpportunityCostMetric(
          label: 'Truth support',
          value: '${truth.commandScore}',
          unit: '/100',
          status: truth.commandLabel,
          summary:
              'The stronger the truth floor, the more accurately the system can price both sides of the refresh tradeoff.',
          progress: truth.commandScore / 100,
          accent: const Color(0xFF38BDF8),
        ),
      ],
      lanes: _buildLanes(
        deferral: deferral,
        roi: roi,
        triggerMap: triggerMap,
        actionWindow: actionWindow,
        waitingCost: waitingCost,
        earlyRefreshCost: earlyRefreshCost,
      ),
      evidence: _buildEvidence(
        deferral: deferral,
        roi: roi,
        triggerMap: triggerMap,
        actionWindow: actionWindow,
        truth: truth,
      ),
    );
  }

  List<RevalidationOpportunityCostLane> _buildLanes({
    required RevalidationDeferralSnapshot deferral,
    required RevalidationRoiSnapshot roi,
    required RevalidationTriggerMapSnapshot triggerMap,
    required ActionWindowSnapshot actionWindow,
    required int waitingCost,
    required int earlyRefreshCost,
  }) {
    final topTrigger = triggerMap.lanes.isNotEmpty
        ? triggerMap.lanes.first
        : null;
    final topDeferral = deferral.lanes.isNotEmpty ? deferral.lanes.first : null;
    final waitDominant = waitingCost > earlyRefreshCost + 12;
    final earlyDominant = earlyRefreshCost > waitingCost + 12;
    final boundaryFragile = actionWindow.commandScore < 66;

    final lanes = <RevalidationOpportunityCostLane>[
      RevalidationOpportunityCostLane(
        title: 'Delay too long',
        costLabel: waitDominant
            ? 'Waiting is pricier'
            : 'Waiting cost contained',
        waitCostLabel: '$waitingCost/100 wait cost',
        earlyCostLabel: '$earlyRefreshCost/100 early cost',
        triggerLabel: topTrigger?.triggerLabel ?? 'No dominant trigger yet',
        actionLabel: waitDominant
            ? 'Do not stretch the refresh window because the likely loss from stale logic is already higher than the rebuild cost.'
            : 'A short hold is acceptable because waiting is not yet the dominant source of loss.',
        whyItMatters:
            'A premium system should know when the real danger is stale decisions compounding in the background.',
        accent: waitDominant
            ? const Color(0xFFEF4444)
            : const Color(0xFF64748B),
        progress: (waitingCost / 100).clamp(0.0, 1.0),
      ),
      RevalidationOpportunityCostLane(
        title: 'Refresh too early',
        costLabel: earlyDominant
            ? 'Early refresh is pricier'
            : 'Early refresh cost contained',
        waitCostLabel: '$waitingCost/100 wait cost',
        earlyCostLabel: '$earlyRefreshCost/100 early cost',
        triggerLabel: topDeferral?.windowLabel ?? deferral.commandLabel,
        actionLabel: earlyDominant
            ? 'Hold the refresh a little longer because firing now would spend rebuild effort before enough evidence has accumulated.'
            : 'Refreshing now is not being heavily penalized by thin evidence or weak accumulation.',
        whyItMatters:
            'This prevents expensive churn from refreshing simply because the option is available.',
        accent: earlyDominant
            ? const Color(0xFF8B5CF6)
            : const Color(0xFF64748B),
        progress: (earlyRefreshCost / 100).clamp(0.0, 1.0),
      ),
      RevalidationOpportunityCostLane(
        title: 'Boundary protection',
        costLabel: boundaryFragile ? 'Boundary at risk' : 'Boundary stable',
        waitCostLabel: '${roi.commandScore}/100 refresh ROI',
        earlyCostLabel: '${actionWindow.commandScore}/100 action window',
        triggerLabel: actionWindow.windows.isNotEmpty
            ? actionWindow.windows.first.windowLabel
            : actionWindow.commandLabel,
        actionLabel: boundaryFragile
            ? 'Favor the cheaper side only if it still protects the current timing boundary from collapsing.'
            : 'Use the lower-cost path because the current decision boundary is stable enough to absorb it.',
        whyItMatters:
            'Cost logic is only useful if it still protects the real decision boundary the user cares about.',
        accent: boundaryFragile
            ? const Color(0xFFF59E0B)
            : const Color(0xFF22C55E),
        progress: ((roi.commandScore + actionWindow.commandScore) / 200).clamp(
          0.0,
          1.0,
        ),
      ),
    ];

    lanes.sort((a, b) => b.progress.compareTo(a.progress));
    return lanes;
  }

  List<RevalidationOpportunityCostEvidenceRow> _buildEvidence({
    required RevalidationDeferralSnapshot deferral,
    required RevalidationRoiSnapshot roi,
    required RevalidationTriggerMapSnapshot triggerMap,
    required ActionWindowSnapshot actionWindow,
    required DataTruthSnapshot truth,
  }) {
    return <RevalidationOpportunityCostEvidenceRow>[
      RevalidationOpportunityCostEvidenceRow(
        label: 'Deferral timing',
        value: '${deferral.commandScore}/100',
        source: 'Revalidation Deferral',
        contextLabel:
            'Deferral logic determines how safely the system can wait before opportunity cost starts rising.',
        accent: const Color(0xFF22C55E),
      ),
      RevalidationOpportunityCostEvidenceRow(
        label: 'Refresh ROI',
        value: '${roi.commandScore}/100',
        source: 'Revalidation ROI',
        contextLabel:
            'ROI defines how much value the refresh is likely to buy if it is executed now.',
        accent: const Color(0xFF8B5CF6),
      ),
      RevalidationOpportunityCostEvidenceRow(
        label: 'Top invalidator',
        value: triggerMap.lanes.isNotEmpty
            ? triggerMap.lanes.first.triggerLabel
            : '${triggerMap.commandScore}/100',
        source: 'Revalidation Trigger Map',
        contextLabel:
            'The stronger the top invalidator, the more expensive it becomes to carry stale logic forward.',
        accent: const Color(0xFFEF4444),
      ),
      RevalidationOpportunityCostEvidenceRow(
        label: 'Timing boundary',
        value: actionWindow.windows.isNotEmpty
            ? actionWindow.windows.first.windowLabel
            : '${actionWindow.commandScore}/100',
        source: 'Action Window',
        contextLabel:
            'Fragile action timing makes both over-waiting and over-refreshing more expensive.',
        accent: const Color(0xFFF59E0B),
      ),
      RevalidationOpportunityCostEvidenceRow(
        label: 'Truth floor',
        value: '${truth.commandScore}/100',
        source: 'Data Truth',
        contextLabel:
            'Truth support determines how precisely the system can price both sides of the tradeoff.',
        accent: const Color(0xFF38BDF8),
      ),
    ];
  }

  int _waitingCost({
    required RevalidationDeferralSnapshot deferral,
    required RevalidationRoiSnapshot roi,
    required RevalidationTriggerMapSnapshot triggerMap,
  }) {
    final triggerLead = triggerMap.lanes.isNotEmpty
        ? (triggerMap.lanes.first.progress * 100).round()
        : triggerMap.commandScore;
    return ((roi.commandScore * 0.34) +
            (triggerLead * 0.36) +
            ((100 - deferral.commandScore) * 0.30))
        .round()
        .clamp(0, 100);
  }

  int _earlyRefreshCost({
    required RevalidationDeferralSnapshot deferral,
    required RevalidationRoiSnapshot roi,
    required DataTruthSnapshot truth,
  }) {
    return (((100 - roi.commandScore) * 0.30) +
            ((100 - truth.commandScore) * 0.40) +
            (deferral.commandScore * 0.30))
        .round()
        .clamp(0, 100);
  }
}
