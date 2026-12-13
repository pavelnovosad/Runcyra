import 'package:flutter/material.dart';

import '../../models/action_window_models.dart';
import '../../models/data_truth_models.dart';
import '../../models/decision_drift_guard_models.dart';
import '../../models/execution_dose_models.dart';
import '../../models/recommendation_weighting_models.dart';
import '../../models/user_profile.dart';
import '../truth/data_truth_service.dart';
import 'action_window_service.dart';
import 'decision_drift_guard_service.dart';
import 'recommendation_weighting_service.dart';

class ExecutionDoseService {
  ExecutionDoseService({
    ActionWindowService? actionWindowService,
    RecommendationWeightingService? recommendationWeightingService,
    DecisionDriftGuardService? decisionDriftGuardService,
    DataTruthService? dataTruthService,
  }) : _actionWindowService = actionWindowService ?? ActionWindowService(),
       _recommendationWeightingService =
           recommendationWeightingService ?? RecommendationWeightingService(),
       _decisionDriftGuardService =
           decisionDriftGuardService ?? DecisionDriftGuardService(),
       _dataTruthService = dataTruthService ?? DataTruthService();

  final ActionWindowService _actionWindowService;
  final RecommendationWeightingService _recommendationWeightingService;
  final DecisionDriftGuardService _decisionDriftGuardService;
  final DataTruthService _dataTruthService;

  Future<ExecutionDoseSnapshot> build({required UserProfile profile}) async {
    final window = await _actionWindowService.build(profile: profile);
    final weighting = await _recommendationWeightingService.build(
      profile: profile,
    );
    final drift = await _decisionDriftGuardService.build(profile: profile);
    final truth = await _dataTruthService.build(profile: profile);

    final doses = _buildDoses(
      window: window,
      weighting: weighting,
      drift: drift,
      truth: truth,
    );
    final strongestDose = doses.isEmpty ? 0.0 : doses.first.progress;
    final score =
        ((window.commandScore * 0.30) +
                (weighting.commandScore * 0.24) +
                (drift.commandScore * 0.24) +
                (truth.commandScore * 0.16) +
                (strongestDose * 100 * 0.06))
            .round()
            .clamp(0, 100);

    return ExecutionDoseSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Dose Locked'
          : score >= 68
          ? 'Dose Calibrated'
          : 'Dose Conservative',
      commandSummary:
          'This layer is stronger than a typical recommendation because it decides how hard the user should push the chosen move, not only whether the move is valid.',
      metrics: _buildMetrics(
        window: window,
        weighting: weighting,
        drift: drift,
        truth: truth,
        strongestDose: strongestDose,
      ),
      doses: doses,
      evidence: _buildEvidence(
        window: window,
        weighting: weighting,
        drift: drift,
        truth: truth,
      ),
    );
  }

  List<ExecutionDoseMetric> _buildMetrics({
    required ActionWindowSnapshot window,
    required RecommendationWeightingSnapshot weighting,
    required DecisionDriftGuardSnapshot drift,
    required DataTruthSnapshot truth,
    required double strongestDose,
  }) {
    final topWindow = window.windows.isNotEmpty ? window.windows.first : null;
    return <ExecutionDoseMetric>[
      ExecutionDoseMetric(
        label: 'Dose confidence',
        value: '${(strongestDose * 100).round()}',
        unit: '/100',
        status: topWindow == null ? 'No dose' : topWindow.windowLabel,
        summary:
            'A strong dose only deserves trust when the timing is already clean enough to act.',
        progress: strongestDose,
        accent: topWindow?.accent ?? const Color(0xFFF97316),
      ),
      ExecutionDoseMetric(
        label: 'Weighted pressure',
        value: weighting.weightedQueue.isEmpty
            ? '0'
            : '${weighting.weightedQueue.first.weightedScore}',
        unit: '/100',
        status: weighting.commandLabel,
        summary:
            'The dose should reflect how much weighted leverage the best next move has actually earned.',
        progress: weighting.weightedQueue.isEmpty
            ? 0.0
            : weighting.weightedQueue.first.progress,
        accent: const Color(0xFF22C55E),
      ),
      ExecutionDoseMetric(
        label: 'Drift friction',
        value: '${100 - drift.commandScore}',
        unit: '/100',
        status: drift.commandLabel,
        summary:
            'Higher drift friction forces the system toward smaller, safer doses even if the idea itself is strong.',
        progress: ((100 - drift.commandScore) / 100).clamp(0.0, 1.0),
        accent: const Color(0xFFF97316),
      ),
      ExecutionDoseMetric(
        label: 'Truth coverage',
        value: '${truth.commandScore}',
        unit: '/100',
        status: truth.commandLabel,
        summary:
            'Dose intensity should shrink whenever the data truth layer cannot fully support the decision.',
        progress: truth.commandScore / 100,
        accent: const Color(0xFF06B6D4),
      ),
    ];
  }

  List<ExecutionDoseCard> _buildDoses({
    required ActionWindowSnapshot window,
    required RecommendationWeightingSnapshot weighting,
    required DecisionDriftGuardSnapshot drift,
    required DataTruthSnapshot truth,
  }) {
    final topWindow = window.windows.isNotEmpty ? window.windows.first : null;
    final topMove = weighting.weightedQueue.isNotEmpty
        ? weighting.weightedQueue.first
        : null;
    final topScore = topMove?.weightedScore ?? 0;
    final truthFactor = truth.commandScore / 100;
    final driftFactor = drift.commandScore / 100;
    final timingFactor = topWindow?.progress ?? 0.0;
    final doseConfidence =
        ((topScore / 100) * 0.34) +
        (timingFactor * 0.30) +
        (truthFactor * 0.20) +
        (driftFactor * 0.16);

    final primaryDose = _primaryDoseLabel(
      truthScore: truth.commandScore,
      driftScore: drift.commandScore,
      windowLabel: topWindow?.windowLabel ?? '',
      topScore: topScore,
    );
    final fallbackDose = _fallbackDoseLabel(
      truthScore: truth.commandScore,
      driftScore: drift.commandScore,
      timingProgress: timingFactor,
    );

    return <ExecutionDoseCard>[
      ExecutionDoseCard(
        title: topMove?.title ?? 'Primary intervention dose',
        doseLabel: primaryDose,
        routeLabel: topMove?.routeLabel ?? 'No verified route',
        doseReason: _doseReason(
          doseLabel: primaryDose,
          topScore: topScore,
          timingLabel: topWindow?.windowLabel ?? 'No window',
        ),
        protectionLabel: _protectionLabel(
          truthScore: truth.commandScore,
          driftScore: drift.commandScore,
        ),
        intensityLabel: _intensityLabel(primaryDose),
        whyItMatters:
            'This matters because a valid intervention can still be over-dosed when the day is unstable or the synced evidence stack is still incomplete.',
        accent: _accentForDose(primaryDose),
        progress: doseConfidence.clamp(0.0, 1.0),
      ),
      ExecutionDoseCard(
        title: 'Fallback dose ceiling',
        doseLabel: fallbackDose,
        routeLabel: 'Protective fallback',
        doseReason: fallbackDose == 'Hold'
            ? 'The system should preserve optionality until the next sync or closure event resolves uncertainty.'
            : 'The fallback stays intentionally smaller than the primary so the app does not over-correct on ambiguous days.',
        protectionLabel: fallbackDose == 'Hold'
            ? 'Do not escalate until the data truth layer improves'
            : 'Use only as a light corrective layer',
        intensityLabel: fallbackDose == 'Hold'
            ? 'No active dose'
            : 'Only a low-intensity stabilizer',
        whyItMatters:
            'A stronger product knows how to cap secondary actions so the user does not stack too many interventions onto one unstable day.',
        accent: fallbackDose == 'Hold'
            ? const Color(0xFF64748B)
            : const Color(0xFF06B6D4),
        progress: (doseConfidence * 0.72).clamp(0.0, 1.0),
      ),
    ];
  }

  List<ExecutionDoseEvidenceRow> _buildEvidence({
    required ActionWindowSnapshot window,
    required RecommendationWeightingSnapshot weighting,
    required DecisionDriftGuardSnapshot drift,
    required DataTruthSnapshot truth,
  }) {
    final rows = <ExecutionDoseEvidenceRow>[
      ExecutionDoseEvidenceRow(
        label: 'Action window',
        value: window.windows.isEmpty
            ? 'Missing'
            : window.windows.first.windowLabel,
        source: 'Action Window',
        contextLabel: window.windows.isEmpty
            ? 'No timing decision'
            : window.windows.first.timingLabel,
        accent: window.windows.isEmpty
            ? const Color(0xFFF97316)
            : window.windows.first.accent,
      ),
      ExecutionDoseEvidenceRow(
        label: 'Top weighted move',
        value: weighting.weightedQueue.isEmpty
            ? 'Missing'
            : '${weighting.weightedQueue.first.weightedScore}/100',
        source: 'Recommendation Weighting',
        contextLabel: weighting.weightedQueue.isEmpty
            ? 'No weighted candidate'
            : weighting.weightedQueue.first.memoryBoostLabel,
        accent: weighting.weightedQueue.isEmpty
            ? const Color(0xFFF97316)
            : weighting.weightedQueue.first.accent,
      ),
      ExecutionDoseEvidenceRow(
        label: 'Drift guard',
        value: '${drift.commandScore}/100',
        source: 'Decision Drift Guard',
        contextLabel: drift.commandLabel,
        accent: const Color(0xFFF97316),
      ),
      ExecutionDoseEvidenceRow(
        label: 'Truth layer',
        value: '${truth.commandScore}/100',
        source: 'Data Truth',
        contextLabel: truth.commandLabel,
        accent: const Color(0xFF06B6D4),
      ),
    ];

    if (truth.inputs.isNotEmpty) {
      final live = truth.inputs.where((item) => item.isLive).length;
      rows.add(
        ExecutionDoseEvidenceRow(
          label: 'Live synced inputs',
          value: '$live/${truth.inputs.length}',
          source: 'Health sync coverage',
          contextLabel: live >= 3
              ? 'Dense enough to support firmer dosing'
              : 'Keep dosing conservative',
          accent: live >= 3 ? const Color(0xFF22C55E) : const Color(0xFFF97316),
        ),
      );
    }

    return rows;
  }

  String _primaryDoseLabel({
    required int truthScore,
    required int driftScore,
    required String windowLabel,
    required int topScore,
  }) {
    if (truthScore < 60 || windowLabel == 'Wait for more data') {
      return 'Hold';
    }
    if (driftScore < 65) {
      return 'Light';
    }
    if (windowLabel == 'Execute now' && topScore >= 82 && truthScore >= 78) {
      return 'Full';
    }
    if (windowLabel == 'Execute with guardrails' || topScore >= 68) {
      return 'Standard';
    }
    return 'Light';
  }

  String _fallbackDoseLabel({
    required int truthScore,
    required int driftScore,
    required double timingProgress,
  }) {
    if (truthScore < 60 || timingProgress < 0.55) {
      return 'Hold';
    }
    if (driftScore < 70) {
      return 'Light';
    }
    return 'Standard';
  }

  String _doseReason({
    required String doseLabel,
    required int topScore,
    required String timingLabel,
  }) {
    switch (doseLabel) {
      case 'Full':
        return 'The move earned a high weighted score and a clean timing window, so the system can push at full operating strength.';
      case 'Standard':
        return 'The move is valid and timely, but still needs some protection because the current state is not perfectly clean.';
      case 'Light':
        return 'The move should stay real, but at a smaller dose because either timing or system stability is still soft.';
      default:
        return 'The system should not prescribe real force while the evidence stack is still too weak or the timing is unresolved.';
    }
  }

  String _protectionLabel({required int truthScore, required int driftScore}) {
    if (truthScore < 60) {
      return 'Truth gate is too thin for strong dosing';
    }
    if (driftScore < 68) {
      return 'Drift pressure still requires a protective ceiling';
    }
    return 'Current protection layer can support a stronger move';
  }

  String _intensityLabel(String doseLabel) {
    switch (doseLabel) {
      case 'Full':
        return 'Use the strongest safe version of the intervention';
      case 'Standard':
        return 'Apply the default operating dose';
      case 'Light':
        return 'Use only a stabilizing fraction of the intervention';
      default:
        return 'Do not apply an active dose yet';
    }
  }

  Color _accentForDose(String doseLabel) {
    switch (doseLabel) {
      case 'Full':
        return const Color(0xFF22C55E);
      case 'Standard':
        return const Color(0xFF06B6D4);
      case 'Light':
        return const Color(0xFFF97316);
      default:
        return const Color(0xFF64748B);
    }
  }
}
