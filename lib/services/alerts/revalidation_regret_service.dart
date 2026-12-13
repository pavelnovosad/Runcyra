import 'package:flutter/material.dart';

import '../../models/action_window_models.dart';
import '../../models/data_truth_models.dart';
import '../../models/revalidation_deferral_models.dart';
import '../../models/revalidation_opportunity_cost_models.dart';
import '../../models/revalidation_regret_models.dart';
import '../../models/revalidation_roi_models.dart';
import '../../models/revalidation_trigger_map_models.dart';
import '../../models/user_profile.dart';
import '../truth/data_truth_service.dart';
import 'action_window_service.dart';
import 'revalidation_deferral_service.dart';
import 'revalidation_opportunity_cost_service.dart';
import 'revalidation_roi_service.dart';
import 'revalidation_trigger_map_service.dart';

class RevalidationRegretService {
  RevalidationRegretService({
    RevalidationOpportunityCostService? revalidationOpportunityCostService,
    RevalidationDeferralService? revalidationDeferralService,
    RevalidationRoiService? revalidationRoiService,
    RevalidationTriggerMapService? revalidationTriggerMapService,
    ActionWindowService? actionWindowService,
    DataTruthService? dataTruthService,
  }) : _revalidationOpportunityCostService =
           revalidationOpportunityCostService ??
           RevalidationOpportunityCostService(),
       _revalidationDeferralService =
           revalidationDeferralService ?? RevalidationDeferralService(),
       _revalidationRoiService =
           revalidationRoiService ?? RevalidationRoiService(),
       _revalidationTriggerMapService =
           revalidationTriggerMapService ?? RevalidationTriggerMapService(),
       _actionWindowService = actionWindowService ?? ActionWindowService(),
       _dataTruthService = dataTruthService ?? DataTruthService();

  final RevalidationOpportunityCostService _revalidationOpportunityCostService;
  final RevalidationDeferralService _revalidationDeferralService;
  final RevalidationRoiService _revalidationRoiService;
  final RevalidationTriggerMapService _revalidationTriggerMapService;
  final ActionWindowService _actionWindowService;
  final DataTruthService _dataTruthService;

  Future<RevalidationRegretSnapshot> build({
    required UserProfile profile,
  }) async {
    final opportunityCost = await _revalidationOpportunityCostService.build(
      profile: profile,
    );
    final deferral = await _revalidationDeferralService.build(profile: profile);
    final roi = await _revalidationRoiService.build(profile: profile);
    final triggerMap = await _revalidationTriggerMapService.build(
      profile: profile,
    );
    final actionWindow = await _actionWindowService.build(profile: profile);
    final truth = await _dataTruthService.build(profile: profile);

    final refreshNowRegret = _refreshNowRegret(
      opportunityCost: opportunityCost,
      deferral: deferral,
      truth: truth,
    );
    final deferRegret = _deferRegret(
      opportunityCost: opportunityCost,
      triggerMap: triggerMap,
      roi: roi,
      actionWindow: actionWindow,
    );
    final advantage = (refreshNowRegret - deferRegret).abs().clamp(0, 100);
    final recommendedNow = refreshNowRegret + 4 < deferRegret;
    final score =
        (((100 - refreshNowRegret) * 0.18) +
                ((100 - deferRegret) * 0.18) +
                ((100 - advantage) * 0.24) +
                (truth.commandScore * 0.20) +
                (actionWindow.commandScore * 0.20))
            .round()
            .clamp(0, 100);

    return RevalidationRegretSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Regret Window Clear'
          : score >= 68
          ? 'Regret Window Usable'
          : 'Regret Window Fragile',
      commandSummary:
          'This layer is stronger than a normal refresh timer because it estimates which path is least likely to feel like a bad decision after the next sync, next checkpoint, or next few hours.',
      metrics: <RevalidationRegretMetric>[
        RevalidationRegretMetric(
          label: 'Refresh-now regret',
          value: '$refreshNowRegret',
          unit: '/100',
          status: refreshNowRegret >= 76
              ? 'Refreshing now risky'
              : refreshNowRegret >= 60
              ? 'Refresh-now guarded'
              : 'Refresh-now safe',
          summary:
              'Shows how likely the system is to regret rebuilding immediately because evidence is still too thin or ROI is too soft.',
          progress: refreshNowRegret / 100,
          accent: const Color(0xFF8B5CF6),
        ),
        RevalidationRegretMetric(
          label: 'Defer regret',
          value: '$deferRegret',
          unit: '/100',
          status: deferRegret >= 76
              ? 'Deferral risky'
              : deferRegret >= 60
              ? 'Deferral guarded'
              : 'Deferral safe',
          summary:
              'Shows how likely the system is to regret waiting because trigger force, timing fragility, or stale logic will compound.',
          progress: deferRegret / 100,
          accent: const Color(0xFFEF4444),
        ),
        RevalidationRegretMetric(
          label: 'Decision spread',
          value: '$advantage',
          unit: '/100',
          status: advantage >= 26
              ? 'Winner clear'
              : advantage >= 14
              ? 'Winner leaning'
              : 'Near tie',
          summary:
              'A larger spread means one path is meaningfully less regret-prone. A tiny spread means the system should stay conservative.',
          progress: advantage / 100,
          accent: const Color(0xFFF59E0B),
        ),
        RevalidationRegretMetric(
          label: 'Truth support',
          value: '${truth.commandScore}',
          unit: '/100',
          status: truth.commandLabel,
          summary:
              'Regret logic is only credible when the current truth floor is strong enough to compare both branches honestly.',
          progress: truth.commandScore / 100,
          accent: const Color(0xFF38BDF8),
        ),
      ],
      lanes: _buildLanes(
        opportunityCost: opportunityCost,
        deferral: deferral,
        roi: roi,
        triggerMap: triggerMap,
        actionWindow: actionWindow,
        refreshNowRegret: refreshNowRegret,
        deferRegret: deferRegret,
        recommendedNow: recommendedNow,
      ),
      evidence: _buildEvidence(
        opportunityCost: opportunityCost,
        deferral: deferral,
        roi: roi,
        triggerMap: triggerMap,
        actionWindow: actionWindow,
        truth: truth,
      ),
    );
  }

  int _refreshNowRegret({
    required RevalidationOpportunityCostSnapshot opportunityCost,
    required RevalidationDeferralSnapshot deferral,
    required DataTruthSnapshot truth,
  }) {
    final earlyMetric = opportunityCost.metrics.length > 1
        ? _parseMetric(opportunityCost.metrics[1].value)
        : 60;
    final deferralSafety = deferral.metrics.isNotEmpty
        ? 100 - _parseMetric(deferral.metrics.first.value)
        : 52;
    final truthDrag = ((100 - truth.commandScore) * 0.55).round();
    return ((earlyMetric * 0.48) + (deferralSafety * 0.26) + (truthDrag * 0.26))
        .round()
        .clamp(0, 100);
  }

  int _deferRegret({
    required RevalidationOpportunityCostSnapshot opportunityCost,
    required RevalidationTriggerMapSnapshot triggerMap,
    required RevalidationRoiSnapshot roi,
    required ActionWindowSnapshot actionWindow,
  }) {
    final waitMetric = opportunityCost.metrics.isNotEmpty
        ? _parseMetric(opportunityCost.metrics.first.value)
        : 64;
    final triggerForce = triggerMap.metrics.isNotEmpty
        ? _parseMetric(triggerMap.metrics.first.value)
        : 60;
    final roiPull = roi.metrics.isNotEmpty
        ? _parseMetric(roi.metrics.first.value)
        : 58;
    final timingFragility = 100 - actionWindow.commandScore;
    return ((waitMetric * 0.38) +
            (triggerForce * 0.24) +
            (roiPull * 0.20) +
            (timingFragility * 0.18))
        .round()
        .clamp(0, 100);
  }

  List<RevalidationRegretLane> _buildLanes({
    required RevalidationOpportunityCostSnapshot opportunityCost,
    required RevalidationDeferralSnapshot deferral,
    required RevalidationRoiSnapshot roi,
    required RevalidationTriggerMapSnapshot triggerMap,
    required ActionWindowSnapshot actionWindow,
    required int refreshNowRegret,
    required int deferRegret,
    required bool recommendedNow,
  }) {
    final topTrigger = triggerMap.lanes.isNotEmpty
        ? triggerMap.lanes.first
        : null;
    final topDeferral = deferral.lanes.isNotEmpty ? deferral.lanes.first : null;
    final topCostLane = opportunityCost.lanes.isNotEmpty
        ? opportunityCost.lanes.first
        : null;
    final topWindow = actionWindow.windows.isNotEmpty
        ? actionWindow.windows.first
        : null;

    final lanes = <RevalidationRegretLane>[
      RevalidationRegretLane(
        title: 'Regret branch choice',
        regretLabel: recommendedNow
            ? 'Refresh now is less regrettable'
            : 'Deferral is less regrettable',
        nowLabel: '$refreshNowRegret/100 regret if refresh now',
        deferLabel: '$deferRegret/100 regret if defer',
        bestPathLabel: recommendedNow
            ? 'Choose refresh now'
            : 'Choose a short deferral',
        triggerLabel: topTrigger?.triggerLabel ?? 'No dominant invalidator yet',
        actionLabel: recommendedNow
            ? 'Refresh now because the projected cost of stale logic is higher than the chance of rebuilding too early.'
            : 'Defer briefly because the next clean evidence point is likely to reduce risk more than an immediate rebuild would.',
        whyItMatters:
            'A strong product should not only price cost, but also choose the branch most likely to still look smart after the next real-world update.',
        accent: recommendedNow
            ? const Color(0xFF22C55E)
            : const Color(0xFF8B5CF6),
        progress:
            ((100 - (recommendedNow ? refreshNowRegret : deferRegret)) / 100)
                .clamp(0.0, 1.0),
      ),
      RevalidationRegretLane(
        title: 'Evidence penalty',
        regretLabel: refreshNowRegret > deferRegret
            ? 'Thin evidence penalizes early rebuild'
            : 'Evidence penalty contained',
        nowLabel: topDeferral?.deferralLabel ?? deferral.commandLabel,
        deferLabel: 'Truth floor ${topCostLane?.earlyCostLabel ?? "guarded"}',
        bestPathLabel: refreshNowRegret > deferRegret
            ? 'Wait for cleaner proof'
            : 'Evidence already supports a move',
        triggerLabel:
            'Truth ${roi.commandScore}/100, window ${actionWindow.commandScore}/100',
        actionLabel: refreshNowRegret > deferRegret
            ? 'Stay conservative because a refresh now would be more likely to be regretted as over-eager than helpful.'
            : 'Do not over-penalize action if the truth floor and window quality are already strong enough.',
        whyItMatters:
            'This prevents the system from pretending certainty when the next clean datapoint is likely to change the picture quickly.',
        accent: refreshNowRegret > deferRegret
            ? const Color(0xFF8B5CF6)
            : const Color(0xFF38BDF8),
        progress: (refreshNowRegret / 100).clamp(0.0, 1.0),
      ),
      RevalidationRegretLane(
        title: 'Staleness penalty',
        regretLabel: deferRegret > refreshNowRegret
            ? 'Waiting compounds regret'
            : 'Waiting penalty contained',
        nowLabel: topTrigger?.invalidationLabel ?? triggerMap.commandLabel,
        deferLabel: topWindow?.windowLabel ?? actionWindow.commandLabel,
        bestPathLabel: deferRegret > refreshNowRegret
            ? 'Do not let the branch age out'
            : 'A short hold remains acceptable',
        triggerLabel:
            topCostLane?.waitCostLabel ??
            '${opportunityCost.commandScore}/100 stale cost',
        actionLabel: deferRegret > refreshNowRegret
            ? 'Refresh before the current recommendation drifts too far from the real state of the day.'
            : 'The branch still has some room before stale logic becomes the bigger future mistake.',
        whyItMatters:
            'This protects against the quiet failure mode where waiting feels cheap now but becomes the obviously worse choice a bit later.',
        accent: deferRegret > refreshNowRegret
            ? const Color(0xFFEF4444)
            : const Color(0xFFF59E0B),
        progress: (deferRegret / 100).clamp(0.0, 1.0),
      ),
    ];

    lanes.sort((a, b) => b.progress.compareTo(a.progress));
    return lanes;
  }

  List<RevalidationRegretEvidenceRow> _buildEvidence({
    required RevalidationOpportunityCostSnapshot opportunityCost,
    required RevalidationDeferralSnapshot deferral,
    required RevalidationRoiSnapshot roi,
    required RevalidationTriggerMapSnapshot triggerMap,
    required ActionWindowSnapshot actionWindow,
    required DataTruthSnapshot truth,
  }) {
    return <RevalidationRegretEvidenceRow>[
      RevalidationRegretEvidenceRow(
        label: 'Opportunity-cost spread',
        value: '${opportunityCost.commandScore}/100',
        source: 'Revalidation Opportunity Cost',
        contextLabel:
            'Tradeoff pricing provides the raw cost pressure that regret logic converts into a future-facing branch choice.',
        accent: const Color(0xFFF59E0B),
      ),
      RevalidationRegretEvidenceRow(
        label: 'Deferral safety',
        value: '${deferral.commandScore}/100',
        source: 'Revalidation Deferral',
        contextLabel:
            'Deferral safety tells the system whether waiting is genuinely safe or only feels convenient in the moment.',
        accent: const Color(0xFF22C55E),
      ),
      RevalidationRegretEvidenceRow(
        label: 'Refresh ROI',
        value: '${roi.commandScore}/100',
        source: 'Revalidation ROI',
        contextLabel:
            'ROI defines how much decision quality the system expects to buy if it refreshes now.',
        accent: const Color(0xFF8B5CF6),
      ),
      RevalidationRegretEvidenceRow(
        label: 'Top invalidator',
        value: triggerMap.lanes.isNotEmpty
            ? triggerMap.lanes.first.triggerLabel
            : '${triggerMap.commandScore}/100',
        source: 'Revalidation Trigger Map',
        contextLabel:
            'The dominant invalidator shows what is most likely to make today’s branch look foolish if the system waits too long.',
        accent: const Color(0xFFEF4444),
      ),
      RevalidationRegretEvidenceRow(
        label: 'Action window',
        value: '${actionWindow.commandScore}/100',
        source: 'Action Window',
        contextLabel:
            'Timing fragility prevents regret logic from pushing a branch that looks good on paper but is already losing its live execution window.',
        accent: const Color(0xFF38BDF8),
      ),
      RevalidationRegretEvidenceRow(
        label: 'Truth floor',
        value: '${truth.commandScore}/100',
        source: 'Data Truth',
        contextLabel:
            'Truth depth is the hard floor under every regret estimate. When it drops, the whole branch choice becomes more conservative.',
        accent: const Color(0xFF06B6D4),
      ),
    ];
  }

  int _parseMetric(String raw) {
    return int.tryParse(raw.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
  }
}
