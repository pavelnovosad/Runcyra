import 'package:flutter/material.dart';

import '../../models/action_window_models.dart';
import '../../models/data_truth_models.dart';
import '../../models/revalidation_deferral_models.dart';
import '../../models/revalidation_roi_models.dart';
import '../../models/revalidation_trigger_map_models.dart';
import '../../models/user_profile.dart';
import '../truth/data_truth_service.dart';
import 'action_window_service.dart';
import 'revalidation_roi_service.dart';
import 'revalidation_trigger_map_service.dart';

class RevalidationDeferralService {
  RevalidationDeferralService({
    RevalidationRoiService? revalidationRoiService,
    RevalidationTriggerMapService? revalidationTriggerMapService,
    ActionWindowService? actionWindowService,
    DataTruthService? dataTruthService,
  }) : _revalidationRoiService =
           revalidationRoiService ?? RevalidationRoiService(),
       _revalidationTriggerMapService =
           revalidationTriggerMapService ?? RevalidationTriggerMapService(),
       _actionWindowService = actionWindowService ?? ActionWindowService(),
       _dataTruthService = dataTruthService ?? DataTruthService();

  final RevalidationRoiService _revalidationRoiService;
  final RevalidationTriggerMapService _revalidationTriggerMapService;
  final ActionWindowService _actionWindowService;
  final DataTruthService _dataTruthService;

  Future<RevalidationDeferralSnapshot> build({
    required UserProfile profile,
  }) async {
    final roi = await _revalidationRoiService.build(profile: profile);
    final triggerMap = await _revalidationTriggerMapService.build(
      profile: profile,
    );
    final actionWindow = await _actionWindowService.build(profile: profile);
    final truth = await _dataTruthService.build(profile: profile);

    final deferSafety = _deferSafety(
      roi: roi,
      truth: truth,
      actionWindow: actionWindow,
    );
    final batchValue = _batchValue(
      roi: roi,
      triggerMap: triggerMap,
      truth: truth,
    );
    final urgency = _refreshUrgency(roi: roi, triggerMap: triggerMap);
    final score =
        ((deferSafety * 0.32) +
                (batchValue * 0.22) +
                ((100 - urgency) * 0.24) +
                (truth.commandScore * 0.22))
            .round()
            .clamp(0, 100);

    return RevalidationDeferralSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Deferral Smart'
          : score >= 68
          ? 'Deferral Usable'
          : 'Deferral Tight',
      commandSummary:
          'This layer is stronger than a normal delay button because it shows when waiting for the next clean sync or checkpoint is smarter than refreshing immediately.',
      metrics: <RevalidationDeferralMetric>[
        RevalidationDeferralMetric(
          label: 'Deferral safety',
          value: '$deferSafety',
          unit: '/100',
          status: deferSafety >= 76
              ? 'Safe to wait'
              : deferSafety >= 60
              ? 'Guarded wait'
              : 'Weak wait',
          summary:
              'Shows whether postponing the refresh is unlikely to materially hurt the next decision.',
          progress: deferSafety / 100,
          accent: const Color(0xFF22C55E),
        ),
        RevalidationDeferralMetric(
          label: 'Batch value',
          value: '$batchValue',
          unit: '/100',
          status: batchValue >= 76
              ? 'Batch now'
              : batchValue >= 60
              ? 'Possible batch'
              : 'Low batch value',
          summary:
              'Higher batch value means the next sync or checkpoint should add enough evidence to make waiting efficient.',
          progress: batchValue / 100,
          accent: const Color(0xFF8B5CF6),
        ),
        RevalidationDeferralMetric(
          label: 'Refresh urgency',
          value: '$urgency',
          unit: '/100',
          status: urgency >= 76
              ? 'Refresh pressing'
              : urgency >= 60
              ? 'Watch urgency'
              : 'Urgency low',
          summary:
              'If urgency is high, deferral should be short or avoided even when waiting looks convenient.',
          progress: urgency / 100,
          accent: const Color(0xFFEF4444),
        ),
        RevalidationDeferralMetric(
          label: 'Truth support',
          value: '${truth.commandScore}',
          unit: '/100',
          status: truth.commandLabel,
          summary:
              'The stronger the truth floor, the more confidently the app can defer without losing decision integrity.',
          progress: truth.commandScore / 100,
          accent: const Color(0xFF38BDF8),
        ),
      ],
      lanes: _buildLanes(
        roi: roi,
        triggerMap: triggerMap,
        actionWindow: actionWindow,
        truth: truth,
        deferSafety: deferSafety,
        batchValue: batchValue,
        urgency: urgency,
      ),
      evidence: _buildEvidence(
        roi: roi,
        triggerMap: triggerMap,
        actionWindow: actionWindow,
        truth: truth,
      ),
    );
  }

  List<RevalidationDeferralLane> _buildLanes({
    required RevalidationRoiSnapshot roi,
    required RevalidationTriggerMapSnapshot triggerMap,
    required ActionWindowSnapshot actionWindow,
    required DataTruthSnapshot truth,
    required int deferSafety,
    required int batchValue,
    required int urgency,
  }) {
    final topRoi = roi.lanes.isNotEmpty ? roi.lanes.first : null;
    final topTrigger = triggerMap.lanes.isNotEmpty
        ? triggerMap.lanes.first
        : null;
    final canWait = deferSafety >= 74 && urgency < 62;
    final shouldBatch = batchValue >= 72 && truth.commandScore < 80;
    final holdShort = urgency >= 68 || actionWindow.commandScore < 64;

    final lanes = <RevalidationDeferralLane>[
      RevalidationDeferralLane(
        title: 'Refresh now',
        windowLabel: holdShort ? 'Do now' : 'Optional now',
        deferralLabel:
            '$urgency/100 urgency • ${roi.commandScore}/100 ROI support',
        triggerLabel: topTrigger?.triggerLabel ?? 'No dominant trigger yet',
        reasonLabel: holdShort
            ? 'The current trigger is strong enough that waiting risks carrying stale logic too far.'
            : 'A refresh now is valid, but not automatically better than a short deferral.',
        actionLabel: holdShort
            ? 'Refresh immediately because the value of waiting is too low for the current trigger pressure.'
            : 'Only refresh now if the user needs a sharper boundary before the next checkpoint lands.',
        whyItMatters:
            'The best systems know when not to wait, not just when to wait.',
        accent: holdShort ? const Color(0xFFEF4444) : const Color(0xFFF59E0B),
        progress: ((urgency + roi.commandScore) / 200).clamp(0.0, 1.0),
      ),
      RevalidationDeferralLane(
        title: 'Batch with next sync',
        windowLabel: shouldBatch ? 'Best batch window' : 'Conditional batch',
        deferralLabel:
            '$batchValue/100 batch value • ${truth.commandScore}/100 truth',
        triggerLabel: topRoi?.roiLabel ?? 'No clear ROI lane available yet',
        reasonLabel: shouldBatch
            ? 'The next clean sync should add enough evidence to make one combined refresh more valuable than two smaller ones.'
            : 'Batching only makes sense if the next sync is expected to materially strengthen the evidence floor.',
        actionLabel: shouldBatch
            ? 'Wait for the next clean synced packet and refresh once with the larger evidence set.'
            : 'Do not batch by default unless the next sync window is near and likely to be informative.',
        whyItMatters:
            'Batching prevents wasteful micro-refreshes when the next evidence packet is close and high leverage.',
        accent: shouldBatch ? const Color(0xFF8B5CF6) : const Color(0xFF64748B),
        progress: (batchValue / 100).clamp(0.0, 1.0),
      ),
      RevalidationDeferralLane(
        title: 'Hold until next checkpoint',
        windowLabel: canWait ? 'Safe deferral window' : 'Short hold only',
        deferralLabel:
            '$deferSafety/100 safe deferral • ${actionWindow.commandScore}/100 action window',
        triggerLabel: actionWindow.windows.isNotEmpty
            ? actionWindow.windows.first.windowLabel
            : actionWindow.commandLabel,
        reasonLabel: canWait
            ? 'Current timing and truth support are stable enough that waiting for the next meaningful checkpoint is unlikely to damage the next decision.'
            : 'Deferral should stay brief because the current decision boundary is not stable enough for a long hold.',
        actionLabel: canWait
            ? 'Hold the refresh until the next meaningful checkpoint instead of spending effort now.'
            : 'If you defer, keep it short and tied to a specific next checkpoint, not an open-ended wait.',
        whyItMatters:
            'Deferral is valuable only when it preserves quality while reducing unnecessary refresh churn.',
        accent: canWait ? const Color(0xFF22C55E) : const Color(0xFFF59E0B),
        progress: (deferSafety / 100).clamp(0.0, 1.0),
      ),
    ];

    lanes.sort((a, b) => b.progress.compareTo(a.progress));
    return lanes;
  }

  List<RevalidationDeferralEvidenceRow> _buildEvidence({
    required RevalidationRoiSnapshot roi,
    required RevalidationTriggerMapSnapshot triggerMap,
    required ActionWindowSnapshot actionWindow,
    required DataTruthSnapshot truth,
  }) {
    return <RevalidationDeferralEvidenceRow>[
      RevalidationDeferralEvidenceRow(
        label: 'Refresh ROI',
        value: '${roi.commandScore}/100',
        source: 'Revalidation ROI',
        contextLabel:
            'Higher ROI raises the cost of waiting because the immediate refresh is likely to buy real decision quality.',
        accent: const Color(0xFF22C55E),
      ),
      RevalidationDeferralEvidenceRow(
        label: 'Top trigger',
        value: triggerMap.lanes.isNotEmpty
            ? triggerMap.lanes.first.triggerLabel
            : '${triggerMap.commandScore}/100',
        source: 'Revalidation Trigger Map',
        contextLabel:
            'Trigger dominance decides whether deferral is safe or likely to carry stale logic too far.',
        accent: const Color(0xFFEF4444),
      ),
      RevalidationDeferralEvidenceRow(
        label: 'Timing boundary',
        value: actionWindow.windows.isNotEmpty
            ? actionWindow.windows.first.windowLabel
            : '${actionWindow.commandScore}/100',
        source: 'Action Window',
        contextLabel:
            'A fragile timing boundary lowers the safe length of any deferral.',
        accent: const Color(0xFF8B5CF6),
      ),
      RevalidationDeferralEvidenceRow(
        label: 'Truth floor',
        value: '${truth.commandScore}/100',
        source: 'Data Truth',
        contextLabel:
            'Strong truth support lets the system wait for the next evidence packet without collapsing confidence.',
        accent: const Color(0xFF38BDF8),
      ),
    ];
  }

  int _deferSafety({
    required RevalidationRoiSnapshot roi,
    required DataTruthSnapshot truth,
    required ActionWindowSnapshot actionWindow,
  }) {
    return (((100 - roi.commandScore) * 0.34) +
            (truth.commandScore * 0.38) +
            (actionWindow.commandScore * 0.28))
        .round()
        .clamp(0, 100);
  }

  int _batchValue({
    required RevalidationRoiSnapshot roi,
    required RevalidationTriggerMapSnapshot triggerMap,
    required DataTruthSnapshot truth,
  }) {
    final triggerLead = triggerMap.lanes.isNotEmpty
        ? (triggerMap.lanes.first.progress * 100).round()
        : triggerMap.commandScore;
    return (((100 - roi.commandScore) * 0.24) +
            ((100 - truth.commandScore) * 0.34) +
            (triggerLead * 0.42))
        .round()
        .clamp(0, 100);
  }

  int _refreshUrgency({
    required RevalidationRoiSnapshot roi,
    required RevalidationTriggerMapSnapshot triggerMap,
  }) {
    final triggerLead = triggerMap.lanes.isNotEmpty
        ? (triggerMap.lanes.first.progress * 100).round()
        : triggerMap.commandScore;
    return ((roi.commandScore * 0.52) + (triggerLead * 0.48)).round().clamp(
      0,
      100,
    );
  }
}
