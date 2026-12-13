import 'package:flutter/material.dart';

import '../../models/action_window_models.dart';
import '../../models/confidence_envelope_models.dart';
import '../../models/data_truth_models.dart';
import '../../models/decision_drift_guard_models.dart';
import '../../models/recommendation_weighting_models.dart';
import '../../models/user_profile.dart';
import '../truth/data_truth_service.dart';
import 'confidence_envelope_service.dart';
import 'decision_drift_guard_service.dart';
import 'recommendation_weighting_service.dart';

class ActionWindowService {
  ActionWindowService({
    RecommendationWeightingService? recommendationWeightingService,
    ConfidenceEnvelopeService? confidenceEnvelopeService,
    DecisionDriftGuardService? decisionDriftGuardService,
    DataTruthService? dataTruthService,
  }) : _recommendationWeightingService =
           recommendationWeightingService ?? RecommendationWeightingService(),
       _confidenceEnvelopeService =
           confidenceEnvelopeService ?? ConfidenceEnvelopeService(),
       _decisionDriftGuardService =
           decisionDriftGuardService ?? DecisionDriftGuardService(),
       _dataTruthService = dataTruthService ?? DataTruthService();

  final RecommendationWeightingService _recommendationWeightingService;
  final ConfidenceEnvelopeService _confidenceEnvelopeService;
  final DecisionDriftGuardService _decisionDriftGuardService;
  final DataTruthService _dataTruthService;

  Future<ActionWindowSnapshot> build({required UserProfile profile}) async {
    final weighting = await _recommendationWeightingService.build(
      profile: profile,
    );
    final envelope = await _confidenceEnvelopeService.build(profile: profile);
    final drift = await _decisionDriftGuardService.build(profile: profile);
    final truth = await _dataTruthService.build(profile: profile);

    final windows = _buildWindows(
      weighting: weighting,
      envelope: envelope,
      drift: drift,
      truth: truth,
    );
    final strongestWindow = windows.isEmpty ? 0.0 : windows.first.progress;
    final liveInputs = truth.inputs.where((item) => item.isLive).length;
    final score =
        ((weighting.commandScore * 0.28) +
                (envelope.commandScore * 0.24) +
                (drift.commandScore * 0.24) +
                (truth.commandScore * 0.18) +
                (strongestWindow * 100 * 0.06))
            .round()
            .clamp(0, 100);

    return ActionWindowSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Window Clear'
          : score >= 68
          ? 'Window Conditional'
          : 'Window Tight',
      commandSummary:
          'This layer is stronger than a plain recommendation because it decides whether the top move deserves execution now, later, or not yet based on real synced support, drift pressure, and decision boundary strength.',
      metrics: <ActionWindowMetric>[
        ActionWindowMetric(
          label: 'Top window',
          value: windows.isEmpty
              ? '0'
              : '${(windows.first.progress * 100).round()}',
          unit: '/100',
          status: windows.isEmpty
              ? 'No valid action'
              : windows.first.windowLabel,
          summary:
              'A premium action system should know not only what to do, but whether the current evidence is strong enough to do it now.',
          progress: strongestWindow,
          accent: windows.isEmpty
              ? const Color(0xFFF97316)
              : windows.first.accent,
        ),
        ActionWindowMetric(
          label: 'Truth-backed inputs',
          value: '$liveInputs',
          unit: '/${truth.inputs.length}',
          status: liveInputs >= 3
              ? 'Dense'
              : liveInputs >= 2
              ? 'Usable'
              : 'Thin',
          summary:
              'Action timing should only tighten when enough synced inputs are actually live and current.',
          progress: truth.inputs.isEmpty
              ? 0.0
              : liveInputs / truth.inputs.length,
          accent: const Color(0xFF06B6D4),
        ),
        ActionWindowMetric(
          label: 'Drift stability',
          value: '${drift.commandScore}',
          unit: '/100',
          status: drift.commandLabel,
          summary:
              'If the day is drifting away from the plan, the best next move may still need a smaller or later window.',
          progress: drift.commandScore / 100,
          accent: const Color(0xFFF97316),
        ),
        ActionWindowMetric(
          label: 'Boundary confidence',
          value: '${envelope.commandScore}',
          unit: '/100',
          status: envelope.commandLabel,
          summary:
              'A strong window needs a meaningful edge over the alternative, not just a shallow lead.',
          progress: envelope.commandScore / 100,
          accent: const Color(0xFF22C55E),
        ),
      ],
      windows: windows,
      evidence: _buildEvidence(truth: truth, drift: drift),
    );
  }

  List<ActionWindowCard> _buildWindows({
    required RecommendationWeightingSnapshot weighting,
    required ConfidenceEnvelopeSnapshot envelope,
    required DecisionDriftGuardSnapshot drift,
    required DataTruthSnapshot truth,
  }) {
    final top = weighting.weightedQueue.isNotEmpty
        ? weighting.weightedQueue.first
        : null;
    final second = weighting.weightedQueue.length > 1
        ? weighting.weightedQueue[1]
        : null;
    final lead = top == null || second == null
        ? 0
        : (top.weightedScore - second.weightedScore).clamp(0, 100);
    final truthFactor = truth.commandScore / 100;
    final driftFactor = drift.commandScore / 100;
    final envelopeFactor = envelope.commandScore / 100;
    final executeNowScore =
        ((lead / 100) * 0.32) +
        (truthFactor * 0.28) +
        (driftFactor * 0.22) +
        (envelopeFactor * 0.18);
    final delayScore =
        ((1 - (lead / 100).clamp(0.0, 1.0)) * 0.24) +
        ((1 - driftFactor) * 0.34) +
        ((1 - truthFactor) * 0.24) +
        ((1 - envelopeFactor) * 0.18);

    final cards = <ActionWindowCard>[
      ActionWindowCard(
        title: top?.title ?? 'Top intervention window',
        windowLabel: _windowLabel(
          executeNowScore: executeNowScore,
          truthScore: truth.commandScore,
          driftScore: drift.commandScore,
        ),
        routeLabel: top?.routeLabel ?? 'No verified route yet',
        timingLabel: _timingLabel(
          executeNowScore: executeNowScore,
          driftScore: drift.commandScore,
          truthScore: truth.commandScore,
        ),
        readinessLabel:
            '${top?.weightedScore ?? 0}/100 weighted • +$lead pts over next best',
        guardrailLabel: _guardrailLabel(
          truthScore: truth.commandScore,
          driftScore: drift.commandScore,
          envelopeScore: envelope.commandScore,
        ),
        whyItMatters:
            'This matters because even a strong intervention should not be pushed with full force when the day is drifting or the synced evidence is still too thin.',
        accent: _accentForWindow(executeNowScore),
        progress: executeNowScore.clamp(0.0, 1.0),
      ),
      ActionWindowCard(
        title: 'Alternative timing path',
        windowLabel: delayScore >= 0.62
            ? 'Delay and verify'
            : 'Keep as fallback',
        routeLabel: second?.routeLabel ?? 'No stable fallback yet',
        timingLabel: delayScore >= 0.62
            ? 'Wait for stronger synced confirmation before switching'
            : 'Keep visible, but do not override the primary window yet',
        readinessLabel:
            '${second?.weightedScore ?? 0}/100 weighted alternative',
        guardrailLabel: delayScore >= 0.62
            ? 'Only elevate this path if truth or drift changes materially'
            : 'Fallback stays secondary while the primary lead holds',
        whyItMatters:
            'A better system should know when a good alternative deserves patience instead of immediate promotion.',
        accent: delayScore >= 0.62
            ? const Color(0xFF06B6D4)
            : const Color(0xFF64748B),
        progress: delayScore.clamp(0.0, 1.0),
      ),
    ];

    return cards;
  }

  List<ActionWindowEvidenceRow> _buildEvidence({
    required DataTruthSnapshot truth,
    required DecisionDriftGuardSnapshot drift,
  }) {
    final rows = truth.inputs
        .map(
          (input) => ActionWindowEvidenceRow(
            label: input.label,
            value: input.value,
            source: input.source,
            freshnessLabel: input.windowLabel,
            accent: input.accent,
          ),
        )
        .toList(growable: true);

    if (drift.drifts.isNotEmpty) {
      final topDrift = drift.drifts.first;
      rows.add(
        ActionWindowEvidenceRow(
          label: 'Top drift check',
          value: topDrift.driftLabel,
          source: 'Decision Drift Guard',
          freshnessLabel: topDrift.correctionLabel,
          accent: topDrift.accent,
        ),
      );
    }

    return rows;
  }

  String _windowLabel({
    required double executeNowScore,
    required int truthScore,
    required int driftScore,
  }) {
    if (truthScore < 60) {
      return 'Wait for more data';
    }
    if (executeNowScore >= 0.78 && driftScore >= 72) {
      return 'Execute now';
    }
    if (executeNowScore >= 0.62) {
      return 'Execute with guardrails';
    }
    return 'Hold and re-check';
  }

  String _timingLabel({
    required double executeNowScore,
    required int driftScore,
    required int truthScore,
  }) {
    if (truthScore < 60) {
      return 'The evidence is still too thin to deserve a hard push';
    }
    if (executeNowScore >= 0.78 && driftScore >= 72) {
      return 'The current window is strong enough to act without waiting';
    }
    if (executeNowScore >= 0.62) {
      return 'Act now, but use a smaller dose and verify the response';
    }
    return 'Let the next sync or closure event tighten the window first';
  }

  String _guardrailLabel({
    required int truthScore,
    required int driftScore,
    required int envelopeScore,
  }) {
    if (truthScore < 60) {
      return 'Do not escalate while the truth gate is still thin';
    }
    if (driftScore < 68) {
      return 'Compress the day before trying a stronger intervention';
    }
    if (envelopeScore < 68) {
      return 'Keep the alternative visible because the lead is still soft';
    }
    return 'The current evidence stack supports a focused move';
  }

  Color _accentForWindow(double score) {
    if (score >= 0.78) {
      return const Color(0xFF22C55E);
    }
    if (score >= 0.62) {
      return const Color(0xFF06B6D4);
    }
    return const Color(0xFFF97316);
  }
}
