import 'package:flutter/material.dart';

import '../../models/confidence_decay_radar_models.dart';
import '../../models/confidence_preservation_models.dart';
import '../../models/data_truth_models.dart';
import '../../models/decision_validity_horizon_models.dart';
import '../../models/performance_center_snapshot.dart';
import '../../models/user_profile.dart';
import '../performance/performance_center_service.dart';
import '../truth/data_truth_service.dart';
import 'confidence_decay_radar_service.dart';
import 'confidence_preservation_service.dart';

class DecisionValidityHorizonService {
  DecisionValidityHorizonService({
    ConfidenceDecayRadarService? confidenceDecayRadarService,
    ConfidencePreservationService? confidencePreservationService,
    DataTruthService? dataTruthService,
    PerformanceCenterService? performanceCenterService,
  }) : _confidenceDecayRadarService =
           confidenceDecayRadarService ?? ConfidenceDecayRadarService(),
       _confidencePreservationService =
           confidencePreservationService ?? ConfidencePreservationService(),
       _dataTruthService = dataTruthService ?? DataTruthService(),
       _performanceCenterService =
           performanceCenterService ?? PerformanceCenterService();

  final ConfidenceDecayRadarService _confidenceDecayRadarService;
  final ConfidencePreservationService _confidencePreservationService;
  final DataTruthService _dataTruthService;
  final PerformanceCenterService _performanceCenterService;

  Future<DecisionValidityHorizonSnapshot> build({
    required UserProfile profile,
  }) async {
    final decay = await _confidenceDecayRadarService.build(profile: profile);
    final preservation = await _confidencePreservationService.build(
      profile: profile,
    );
    final truth = await _dataTruthService.build(profile: profile);
    final performance = await _performanceCenterService.build(profile: profile);

    final liveHorizon = _liveHorizon(
      decay: decay,
      preservation: preservation,
      truth: truth,
    );
    final sessionHorizon = _sessionHorizon(
      decay: decay,
      preservation: preservation,
      performance: performance,
    );
    final nextDayHorizon = _nextDayHorizon(
      preservation: preservation,
      truth: truth,
      performance: performance,
    );
    final score =
        ((liveHorizon * 0.28) +
                (sessionHorizon * 0.32) +
                (nextDayHorizon * 0.20) +
                (preservation.commandScore * 0.20))
            .round()
            .clamp(0, 100);

    return DecisionValidityHorizonSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Horizon Stable'
          : score >= 68
          ? 'Horizon Guarded'
          : 'Horizon Short',
      commandSummary:
          'This layer is stronger than a normal recommendation card because it tells you how long the current decision is still valid before the evidence stack needs a refresh.',
      metrics: _buildMetrics(
        liveHorizon: liveHorizon,
        sessionHorizon: sessionHorizon,
        nextDayHorizon: nextDayHorizon,
        decay: decay,
      ),
      windows: _buildWindows(
        liveHorizon: liveHorizon,
        sessionHorizon: sessionHorizon,
        nextDayHorizon: nextDayHorizon,
        decay: decay,
        preservation: preservation,
        truth: truth,
        performance: performance,
      ),
      evidence: _buildEvidence(
        decay: decay,
        preservation: preservation,
        truth: truth,
        performance: performance,
      ),
    );
  }

  List<DecisionValidityMetric> _buildMetrics({
    required int liveHorizon,
    required int sessionHorizon,
    required int nextDayHorizon,
    required ConfidenceDecayRadarSnapshot decay,
  }) {
    return <DecisionValidityMetric>[
      DecisionValidityMetric(
        label: 'Live horizon',
        value: '$liveHorizon',
        unit: '/100',
        status: liveHorizon >= 76
            ? 'Stable now'
            : liveHorizon >= 60
            ? 'Usable now'
            : 'Short now',
        summary:
            'How long the current recommendation should stay valid in the live moment before a refresh is needed.',
        progress: liveHorizon / 100,
        accent: const Color(0xFF22C55E),
      ),
      DecisionValidityMetric(
        label: 'Session horizon',
        value: '$sessionHorizon',
        unit: '/100',
        status: sessionHorizon >= 76
            ? 'Session-safe'
            : sessionHorizon >= 60
            ? 'Session-guarded'
            : 'Session-fragile',
        summary:
            'Whether the current decision can survive the rest of the session without quietly expiring.',
        progress: sessionHorizon / 100,
        accent: const Color(0xFF14B8A6),
      ),
      DecisionValidityMetric(
        label: 'Next-day horizon',
        value: '$nextDayHorizon',
        unit: '/100',
        status: nextDayHorizon >= 76
            ? 'Carries forward'
            : nextDayHorizon >= 60
            ? 'Partial carry'
            : 'Expires overnight',
        summary:
            'How much of the current decision logic remains trustworthy by the next operating day.',
        progress: nextDayHorizon / 100,
        accent: const Color(0xFF8B5CF6),
      ),
      DecisionValidityMetric(
        label: 'Decay drag',
        value: '${100 - decay.commandScore}',
        unit: '/100',
        status: decay.commandScore >= 76
            ? 'Low drag'
            : decay.commandScore >= 60
            ? 'Some drag'
            : 'Heavy drag',
        summary:
            'Faster decay shortens how long any current recommendation can honestly stay valid.',
        progress: (100 - decay.commandScore) / 100,
        accent: const Color(0xFFEF4444),
      ),
    ];
  }

  List<DecisionValidityWindow> _buildWindows({
    required int liveHorizon,
    required int sessionHorizon,
    required int nextDayHorizon,
    required ConfidenceDecayRadarSnapshot decay,
    required ConfidencePreservationSnapshot preservation,
    required DataTruthSnapshot truth,
    required PerformanceCenterSnapshot performance,
  }) {
    return <DecisionValidityWindow>[
      _window(
        title: 'Immediate decision horizon',
        score: liveHorizon,
        horizonLabel: liveHorizon >= 76
            ? 'Valid now'
            : liveHorizon >= 60
            ? 'Valid with guardrails'
            : 'Re-check soon',
        triggerLabel:
            '${truth.commandScore}/100 truth • ${decay.commandScore}/100 decay control',
        expiryLabel:
            'This is how long the current recommendation can stay trusted without a meaningful new input.',
        actionLabel: liveHorizon >= 76
            ? 'Current move is valid right now'
            : liveHorizon >= 60
            ? 'Use it, but set an earlier review point'
            : 'Treat this recommendation as near-expiry',
      ),
      _window(
        title: 'Session validity horizon',
        score: sessionHorizon,
        horizonLabel: sessionHorizon >= 76
            ? 'Valid through session'
            : sessionHorizon >= 60
            ? 'May expire mid-session'
            : 'Likely to expire during session',
        triggerLabel:
            '${performance.bodyEnergy}/100 body energy • ${performance.loadAlignment}/100 load match',
        expiryLabel:
            'This measures whether the recommendation can survive the rest of the current operating block.',
        actionLabel: sessionHorizon >= 76
            ? 'Keep the current plan through the session'
            : sessionHorizon >= 60
            ? 'Plan one mid-session refresh checkpoint'
            : 'Assume this plan needs an earlier revalidation',
      ),
      _window(
        title: 'Next-day carry horizon',
        score: nextDayHorizon,
        horizonLabel: nextDayHorizon >= 76
            ? 'Carries into tomorrow'
            : nextDayHorizon >= 60
            ? 'Partially carries'
            : 'Does not carry',
        triggerLabel:
            '${preservation.commandScore}/100 preserve • ${truth.commandScore}/100 truth',
        expiryLabel:
            'This shows whether tomorrow can still trust the same decision frame or will need a fresh rebuild.',
        actionLabel: nextDayHorizon >= 76
            ? 'The current logic should still hold into the next day'
            : nextDayHorizon >= 60
            ? 'Expect a partial reset tomorrow'
            : 'Treat tomorrow as a fresh decision problem',
      ),
    ]..sort((a, b) => b.progress.compareTo(a.progress));
  }

  DecisionValidityWindow _window({
    required String title,
    required int score,
    required String horizonLabel,
    required String triggerLabel,
    required String expiryLabel,
    required String actionLabel,
  }) {
    return DecisionValidityWindow(
      title: title,
      horizonLabel: '$score/100 • $horizonLabel',
      triggerLabel: triggerLabel,
      expiryLabel: expiryLabel,
      actionLabel: actionLabel,
      whyItMatters:
          'This matters because users should know not just what the best move is, but how long that move stays honest before the data context changes.',
      accent: _accentForScore(score),
      progress: score / 100,
    );
  }

  List<DecisionValidityEvidenceRow> _buildEvidence({
    required ConfidenceDecayRadarSnapshot decay,
    required ConfidencePreservationSnapshot preservation,
    required DataTruthSnapshot truth,
    required PerformanceCenterSnapshot performance,
  }) {
    return <DecisionValidityEvidenceRow>[
      DecisionValidityEvidenceRow(
        label: 'Decay radar',
        value: '${decay.commandScore}/100',
        source: 'Confidence Decay Radar',
        contextLabel:
            'Defines how quickly the current decision context can erode',
        accent: const Color(0xFFEF4444),
      ),
      DecisionValidityEvidenceRow(
        label: 'Preservation planner',
        value: '${preservation.commandScore}/100',
        source: 'Confidence Preservation Planner',
        contextLabel: 'Shows how much protection exists against early expiry',
        accent: const Color(0xFF22C55E),
      ),
      DecisionValidityEvidenceRow(
        label: 'Truth floor',
        value: '${truth.commandScore}/100',
        source: 'Data Truth',
        contextLabel:
            'Lower truth reduces how long any recommendation can stay valid',
        accent: const Color(0xFF38BDF8),
      ),
      DecisionValidityEvidenceRow(
        label: 'Adaptive room',
        value: '${performance.bodyEnergy}/100',
        source: 'Performance sync',
        contextLabel: 'More adaptive room usually extends the validity horizon',
        accent: const Color(0xFF14B8A6),
      ),
    ];
  }

  int _liveHorizon({
    required ConfidenceDecayRadarSnapshot decay,
    required ConfidencePreservationSnapshot preservation,
    required DataTruthSnapshot truth,
  }) {
    return ((decay.commandScore * 0.32) +
            (preservation.commandScore * 0.40) +
            (truth.commandScore * 0.28))
        .round()
        .clamp(0, 100);
  }

  int _sessionHorizon({
    required ConfidenceDecayRadarSnapshot decay,
    required ConfidencePreservationSnapshot preservation,
    required PerformanceCenterSnapshot performance,
  }) {
    return ((decay.commandScore * 0.24) +
            (preservation.commandScore * 0.34) +
            (performance.bodyEnergy * 0.22) +
            (performance.loadAlignment * 0.20))
        .round()
        .clamp(0, 100);
  }

  int _nextDayHorizon({
    required ConfidencePreservationSnapshot preservation,
    required DataTruthSnapshot truth,
    required PerformanceCenterSnapshot performance,
  }) {
    return ((preservation.commandScore * 0.40) +
            (truth.commandScore * 0.28) +
            (performance.bodyEnergy * 0.16) +
            (performance.fuelScore * 0.16))
        .round()
        .clamp(0, 100);
  }

  Color _accentForScore(int score) {
    if (score >= 76) {
      return const Color(0xFF22C55E);
    }
    if (score >= 60) {
      return const Color(0xFFF59E0B);
    }
    return const Color(0xFFEF4444);
  }
}
