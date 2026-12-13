import 'package:flutter/material.dart';

import '../../models/action_window_models.dart';
import '../../models/data_truth_models.dart';
import '../../models/revalidation_payload_models.dart';
import '../../models/revalidation_roi_models.dart';
import '../../models/revalidation_trigger_map_models.dart';
import '../../models/user_profile.dart';
import '../truth/data_truth_service.dart';
import 'action_window_service.dart';
import 'revalidation_payload_service.dart';
import 'revalidation_trigger_map_service.dart';

class RevalidationRoiService {
  RevalidationRoiService({
    RevalidationPayloadService? revalidationPayloadService,
    RevalidationTriggerMapService? revalidationTriggerMapService,
    ActionWindowService? actionWindowService,
    DataTruthService? dataTruthService,
  }) : _revalidationPayloadService =
           revalidationPayloadService ?? RevalidationPayloadService(),
       _revalidationTriggerMapService =
           revalidationTriggerMapService ?? RevalidationTriggerMapService(),
       _actionWindowService = actionWindowService ?? ActionWindowService(),
       _dataTruthService = dataTruthService ?? DataTruthService();

  final RevalidationPayloadService _revalidationPayloadService;
  final RevalidationTriggerMapService _revalidationTriggerMapService;
  final ActionWindowService _actionWindowService;
  final DataTruthService _dataTruthService;

  Future<RevalidationRoiSnapshot> build({required UserProfile profile}) async {
    final payload = await _revalidationPayloadService.build(profile: profile);
    final triggerMap = await _revalidationTriggerMapService.build(
      profile: profile,
    );
    final actionWindow = await _actionWindowService.build(profile: profile);
    final truth = await _dataTruthService.build(profile: profile);

    final refreshGain = _refreshGain(
      payload: payload,
      triggerMap: triggerMap,
      actionWindow: actionWindow,
      truth: truth,
    );
    final refreshCost = _refreshCost(
      payload: payload,
      triggerMap: triggerMap,
      truth: truth,
    );
    final timingDividend = _timingDividend(actionWindow, triggerMap);
    final score =
        ((refreshGain * 0.36) +
                ((100 - refreshCost) * 0.28) +
                (timingDividend * 0.20) +
                (truth.commandScore * 0.16))
            .round()
            .clamp(0, 100);

    return RevalidationRoiSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Refresh ROI Strong'
          : score >= 68
          ? 'Refresh ROI Usable'
          : 'Refresh ROI Thin',
      commandSummary:
          'This layer is stronger than a normal refresh button because it shows whether doing the rebuild now will actually buy enough decision quality to justify the cost.',
      metrics: <RevalidationRoiMetric>[
        RevalidationRoiMetric(
          label: 'Refresh gain',
          value: '$refreshGain',
          unit: '/100',
          status: refreshGain >= 76
              ? 'High gain'
              : refreshGain >= 60
              ? 'Useful gain'
              : 'Modest gain',
          summary:
              'How much sharper the next decision is likely to become if the refresh is executed now.',
          progress: refreshGain / 100,
          accent: const Color(0xFF22C55E),
        ),
        RevalidationRoiMetric(
          label: 'Refresh cost',
          value: '$refreshCost',
          unit: '/100',
          status: refreshCost >= 76
              ? 'Expensive'
              : refreshCost >= 60
              ? 'Meaningful'
              : 'Light',
          summary:
              'Higher cost means the rebuild touches more layers and risks refreshing more than the new evidence really deserves.',
          progress: refreshCost / 100,
          accent: const Color(0xFFEF4444),
        ),
        RevalidationRoiMetric(
          label: 'Timing dividend',
          value: '$timingDividend',
          unit: '/100',
          status: timingDividend >= 76
              ? 'Window improved'
              : timingDividend >= 60
              ? 'Window clarified'
              : 'Window unchanged',
          summary:
              'Measures whether the refresh is likely to materially improve the execute-now versus wait decision.',
          progress: timingDividend / 100,
          accent: const Color(0xFF8B5CF6),
        ),
        RevalidationRoiMetric(
          label: 'Truth support',
          value: '${truth.commandScore}',
          unit: '/100',
          status: truth.commandLabel,
          summary:
              'Strong truth support makes any refresh more valuable because the new output rests on denser real inputs.',
          progress: truth.commandScore / 100,
          accent: const Color(0xFF38BDF8),
        ),
      ],
      lanes: _buildLanes(
        payload: payload,
        triggerMap: triggerMap,
        actionWindow: actionWindow,
        truth: truth,
        refreshGain: refreshGain,
        refreshCost: refreshCost,
        timingDividend: timingDividend,
      ),
      evidence: _buildEvidence(
        payload: payload,
        triggerMap: triggerMap,
        actionWindow: actionWindow,
        truth: truth,
      ),
    );
  }

  List<RevalidationRoiLane> _buildLanes({
    required RevalidationPayloadSnapshot payload,
    required RevalidationTriggerMapSnapshot triggerMap,
    required ActionWindowSnapshot actionWindow,
    required DataTruthSnapshot truth,
    required int refreshGain,
    required int refreshCost,
    required int timingDividend,
  }) {
    final topPayload = payload.lanes.isNotEmpty ? payload.lanes.first : null;
    final topTrigger = triggerMap.lanes.isNotEmpty
        ? triggerMap.lanes.first
        : null;
    final doNow = refreshGain >= 72 && refreshCost <= 62;
    final hold = refreshGain < 60 && truth.commandScore < 68;
    final selective =
        payload.commandScore >= 72 && triggerMap.commandScore >= 70;

    final lanes = <RevalidationRoiLane>[
      RevalidationRoiLane(
        title: 'Immediate refresh value',
        roiLabel: doNow
            ? 'High ROI now'
            : hold
            ? 'Low ROI now'
            : 'Conditional ROI',
        gainLabel: '$refreshGain/100 decision gain',
        costLabel: '$refreshCost/100 rebuild cost',
        refreshLabel: topTrigger?.triggerLabel ?? 'No dominant trigger yet',
        actionLabel: doNow
            ? 'Run the refresh now because the new evidence is likely to materially improve the next decision at an acceptable rebuild cost.'
            : hold
            ? 'Do not force a refresh yet because the gain is too small for the current evidence floor.'
            : 'Refresh only if the user needs a sharper timing answer immediately.',
        whyItMatters:
            'A better system should know whether a refresh is genuinely worth it instead of refreshing just because something changed.',
        accent: doNow
            ? const Color(0xFF22C55E)
            : hold
            ? const Color(0xFFEF4444)
            : const Color(0xFFF59E0B),
        progress: ((refreshGain - refreshCost + 100) / 200).clamp(0.0, 1.0),
      ),
      RevalidationRoiLane(
        title: 'Timing decision uplift',
        roiLabel: timingDividend >= 72
            ? 'Timing upgrade likely'
            : timingDividend >= 56
            ? 'Moderate uplift'
            : 'Little timing gain',
        gainLabel: '$timingDividend/100 timing dividend',
        costLabel: '${actionWindow.commandScore}/100 current window',
        refreshLabel: actionWindow.windows.isNotEmpty
            ? actionWindow.windows.first.windowLabel
            : actionWindow.commandLabel,
        actionLabel: timingDividend >= 72
            ? 'Refresh is valuable because it should materially improve the execute-now versus hold boundary.'
            : timingDividend >= 56
            ? 'Refresh can help, but mainly if the user is close to an action threshold.'
            : 'Refresh is unlikely to change the actual timing recommendation enough to justify urgency.',
        whyItMatters:
            'Most refreshes are only worth doing if they improve a real decision boundary, not just a hidden score.',
        accent: timingDividend >= 72
            ? const Color(0xFF8B5CF6)
            : timingDividend >= 56
            ? const Color(0xFF06B6D4)
            : const Color(0xFF64748B),
        progress: (timingDividend / 100).clamp(0.0, 1.0),
      ),
      RevalidationRoiLane(
        title: 'Selective rebuild leverage',
        roiLabel: selective ? 'Selective edge' : 'Broad rebuild pressure',
        gainLabel: '${payload.commandScore}/100 payload precision',
        costLabel: '${truth.commandScore}/100 truth floor',
        refreshLabel: topPayload?.payloadLabel ?? payload.commandLabel,
        actionLabel: selective
            ? 'Use the refresh now because the system can target the rebuild narrowly and capture most of the decision gain efficiently.'
            : 'Keep refresh pressure lower unless the trigger becomes more dominant or the truth floor strengthens.',
        whyItMatters:
            'ROI rises sharply when the app can refresh precisely instead of paying full-stack cost for a local change.',
        accent: selective ? const Color(0xFF22C55E) : const Color(0xFFF59E0B),
        progress: ((payload.commandScore + truth.commandScore) / 200).clamp(
          0.0,
          1.0,
        ),
      ),
    ];

    lanes.sort((a, b) => b.progress.compareTo(a.progress));
    return lanes;
  }

  List<RevalidationRoiEvidenceRow> _buildEvidence({
    required RevalidationPayloadSnapshot payload,
    required RevalidationTriggerMapSnapshot triggerMap,
    required ActionWindowSnapshot actionWindow,
    required DataTruthSnapshot truth,
  }) {
    return <RevalidationRoiEvidenceRow>[
      RevalidationRoiEvidenceRow(
        label: 'Payload precision',
        value: '${payload.commandScore}/100',
        source: 'Revalidation Payload',
        contextLabel:
            'Higher payload precision raises ROI because the rebuild can stay narrow and efficient.',
        accent: const Color(0xFF22C55E),
      ),
      RevalidationRoiEvidenceRow(
        label: 'Trigger force',
        value: triggerMap.lanes.isNotEmpty
            ? triggerMap.lanes.first.triggerLabel
            : '${triggerMap.commandScore}/100',
        source: 'Revalidation Trigger Map',
        contextLabel:
            'Stronger trigger dominance raises the chance that refreshing now will materially change the next answer.',
        accent: const Color(0xFFEF4444),
      ),
      RevalidationRoiEvidenceRow(
        label: 'Action boundary',
        value: actionWindow.windows.isNotEmpty
            ? actionWindow.windows.first.windowLabel
            : '${actionWindow.commandScore}/100',
        source: 'Action Window',
        contextLabel:
            'ROI rises when the current timing boundary is likely to sharpen after the refresh.',
        accent: const Color(0xFF8B5CF6),
      ),
      RevalidationRoiEvidenceRow(
        label: 'Truth floor',
        value: '${truth.commandScore}/100',
        source: 'Data Truth',
        contextLabel:
            'Weak truth support caps ROI because even a fresh rebuild cannot buy much confidence without better real inputs.',
        accent: const Color(0xFF38BDF8),
      ),
    ];
  }

  int _refreshGain({
    required RevalidationPayloadSnapshot payload,
    required RevalidationTriggerMapSnapshot triggerMap,
    required ActionWindowSnapshot actionWindow,
    required DataTruthSnapshot truth,
  }) {
    final triggerLead = triggerMap.lanes.isNotEmpty
        ? (triggerMap.lanes.first.progress * 100).round()
        : triggerMap.commandScore;
    return ((payload.commandScore * 0.34) +
            (triggerLead * 0.24) +
            (actionWindow.commandScore * 0.20) +
            (truth.commandScore * 0.22))
        .round()
        .clamp(0, 100);
  }

  int _refreshCost({
    required RevalidationPayloadSnapshot payload,
    required RevalidationTriggerMapSnapshot triggerMap,
    required DataTruthSnapshot truth,
  }) {
    final payloadHeaviness = payload.lanes.isNotEmpty
        ? (payload.lanes.first.progress * 100).round()
        : payload.commandScore;
    return ((payloadHeaviness * 0.46) +
            ((100 - truth.commandScore) * 0.24) +
            ((100 - triggerMap.commandScore) * 0.30))
        .round()
        .clamp(0, 100);
  }

  int _timingDividend(
    ActionWindowSnapshot actionWindow,
    RevalidationTriggerMapSnapshot triggerMap,
  ) {
    final topWindow = actionWindow.windows.isNotEmpty
        ? (actionWindow.windows.first.progress * 100).round()
        : actionWindow.commandScore;
    final triggerLead = triggerMap.lanes.isNotEmpty
        ? (triggerMap.lanes.first.progress * 100).round()
        : triggerMap.commandScore;
    return ((topWindow * 0.58) + (triggerLead * 0.42)).round().clamp(0, 100);
  }
}
