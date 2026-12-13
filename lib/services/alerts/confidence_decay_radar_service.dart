import 'package:flutter/material.dart';

import '../../models/confidence_decay_radar_models.dart';
import '../../models/confidence_recovery_eta_models.dart';
import '../../models/data_truth_models.dart';
import '../../models/fallback_mode_models.dart';
import '../../models/performance_center_snapshot.dart';
import '../../models/user_profile.dart';
import '../performance/performance_center_service.dart';
import '../truth/data_truth_service.dart';
import 'confidence_recovery_eta_service.dart';
import 'fallback_mode_service.dart';

class ConfidenceDecayRadarService {
  ConfidenceDecayRadarService({
    ConfidenceRecoveryEtaService? confidenceRecoveryEtaService,
    FallbackModeService? fallbackModeService,
    DataTruthService? dataTruthService,
    PerformanceCenterService? performanceCenterService,
  }) : _confidenceRecoveryEtaService =
           confidenceRecoveryEtaService ?? ConfidenceRecoveryEtaService(),
       _fallbackModeService = fallbackModeService ?? FallbackModeService(),
       _dataTruthService = dataTruthService ?? DataTruthService(),
       _performanceCenterService =
           performanceCenterService ?? PerformanceCenterService();

  final ConfidenceRecoveryEtaService _confidenceRecoveryEtaService;
  final FallbackModeService _fallbackModeService;
  final DataTruthService _dataTruthService;
  final PerformanceCenterService _performanceCenterService;

  Future<ConfidenceDecayRadarSnapshot> build({
    required UserProfile profile,
  }) async {
    final eta = await _confidenceRecoveryEtaService.build(profile: profile);
    final fallback = await _fallbackModeService.build(profile: profile);
    final truth = await _dataTruthService.build(profile: profile);
    final performance = await _performanceCenterService.build(profile: profile);

    final shortDecay = _shortDecay(truth, fallback, performance);
    final overnightDecay = _overnightDecay(truth, fallback, eta);
    final nextDayDecay = _nextDayDecay(fallback, performance, eta);
    final score =
        (((100 - shortDecay) * 0.28) +
                ((100 - overnightDecay) * 0.34) +
                ((100 - nextDayDecay) * 0.20) +
                (eta.commandScore * 0.18))
            .round()
            .clamp(0, 100);

    return ConfidenceDecayRadarSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Decay Controlled'
          : score >= 68
          ? 'Decay Watch'
          : 'Decay Fast',
      commandSummary:
          'This layer is stronger than a passive ETA because it prices the cost of doing nothing and shows how quickly the evidence stack is likely to decay if no refresh happens.',
      metrics: _buildMetrics(
        shortDecay: shortDecay,
        overnightDecay: overnightDecay,
        nextDayDecay: nextDayDecay,
        eta: eta,
      ),
      lanes: _buildLanes(
        shortDecay: shortDecay,
        overnightDecay: overnightDecay,
        nextDayDecay: nextDayDecay,
        truth: truth,
        fallback: fallback,
        performance: performance,
      ),
      evidence: _buildEvidence(
        eta: eta,
        truth: truth,
        fallback: fallback,
        performance: performance,
      ),
    );
  }

  List<ConfidenceDecayMetric> _buildMetrics({
    required int shortDecay,
    required int overnightDecay,
    required int nextDayDecay,
    required ConfidenceRecoveryEtaSnapshot eta,
  }) {
    return <ConfidenceDecayMetric>[
      ConfidenceDecayMetric(
        label: '0-2h decay',
        value: '$shortDecay',
        unit: '/100',
        status: shortDecay <= 28
            ? 'Stable'
            : shortDecay <= 46
            ? 'Sliding'
            : 'Fast',
        summary:
            'How quickly confidence can deteriorate in the next couple of hours if the missing evidence is not refreshed.',
        progress: shortDecay / 100,
        accent: const Color(0xFFEF4444),
      ),
      ConfidenceDecayMetric(
        label: 'Overnight decay',
        value: '$overnightDecay',
        unit: '/100',
        status: overnightDecay <= 28
            ? 'Protected'
            : overnightDecay <= 46
            ? 'Exposed'
            : 'Drifting',
        summary:
            'Whether the system will still hold enough structure by tomorrow morning if the current weak spots are ignored.',
        progress: overnightDecay / 100,
        accent: const Color(0xFF8B5CF6),
      ),
      ConfidenceDecayMetric(
        label: 'Next-day decay',
        value: '$nextDayDecay',
        unit: '/100',
        status: nextDayDecay <= 28
            ? 'Contained'
            : nextDayDecay <= 46
            ? 'Accumulating'
            : 'Compounding',
        summary:
            'How much confidence quality is likely to be lost by the next operating day if no refresh path is taken.',
        progress: nextDayDecay / 100,
        accent: const Color(0xFFF59E0B),
      ),
      ConfidenceDecayMetric(
        label: 'Recovery advantage',
        value: '${eta.commandScore}',
        unit: '/100',
        status: eta.commandLabel,
        summary:
            'High recovery advantage means the user still has a good chance to reverse decay quickly with the right next step.',
        progress: eta.commandScore / 100,
        accent: const Color(0xFF22C55E),
      ),
    ];
  }

  List<ConfidenceDecayLane> _buildLanes({
    required int shortDecay,
    required int overnightDecay,
    required int nextDayDecay,
    required DataTruthSnapshot truth,
    required FallbackModeSnapshot fallback,
    required PerformanceCenterSnapshot performance,
  }) {
    return <ConfidenceDecayLane>[
      _lane(
        title: 'Immediate signal decay',
        decay: shortDecay,
        triggerLabel:
            '${truth.commandScore}/100 truth • ${performance.wellnessSnapshot.confidence.score}/100 synced confidence',
        riskLabel: shortDecay <= 28
            ? 'The signal stack is holding for now, but not indefinitely'
            : shortDecay <= 46
            ? 'Freshness will fade quickly if no new input arrives'
            : 'The decision floor is already decaying too fast to ignore',
        actionLabel: shortDecay <= 28
            ? 'Refresh when convenient, not urgently'
            : shortDecay <= 46
            ? 'Get the next missing input soon'
            : 'Treat data refresh as the top move now',
      ),
      _lane(
        title: 'Overnight confidence drift',
        decay: overnightDecay,
        triggerLabel:
            '${fallback.commandScore}/100 fallback • ${performance.bodyEnergy}/100 body energy',
        riskLabel: overnightDecay <= 28
            ? 'Night structure should preserve most of the current confidence'
            : overnightDecay <= 46
            ? 'Some uncertainty will survive into tomorrow'
            : 'Tomorrow will likely open with a weaker decision stack',
        actionLabel: overnightDecay <= 28
            ? 'Protect the night and expect decent carryover'
            : overnightDecay <= 46
            ? 'Protect sleep and avoid stacking more ambiguity'
            : 'Do not rely on tomorrow fixing this automatically',
      ),
      _lane(
        title: 'Next-day compounding risk',
        decay: nextDayDecay,
        triggerLabel:
            '${performance.loadAlignment}/100 load match • ${performance.fuelScore}/100 fuel',
        riskLabel: nextDayDecay <= 28
            ? 'System quality should survive into the next operating day'
            : nextDayDecay <= 46
            ? 'Weak evidence will start affecting next-day decision range'
            : 'Unresolved gaps are likely to compound into tomorrow',
        actionLabel: nextDayDecay <= 28
            ? 'Use the current plan and refresh opportunistically'
            : nextDayDecay <= 46
            ? 'Reduce tomorrow risk and refresh inputs first'
            : 'Plan tomorrow around degraded confidence unless the stack is refreshed',
      ),
    ]..sort((a, b) => a.progress.compareTo(b.progress));
  }

  ConfidenceDecayLane _lane({
    required String title,
    required int decay,
    required String triggerLabel,
    required String riskLabel,
    required String actionLabel,
  }) {
    return ConfidenceDecayLane(
      title: title,
      decayLabel: '$decay/100 decay pressure',
      triggerLabel: triggerLabel,
      riskLabel: riskLabel,
      actionLabel: actionLabel,
      whyItMatters:
          'This matters because the product should make the cost of waiting visible, not just the benefit of taking action.',
      accent: _accentForDecay(decay),
      progress: decay / 100,
    );
  }

  List<ConfidenceDecayEvidenceRow> _buildEvidence({
    required ConfidenceRecoveryEtaSnapshot eta,
    required DataTruthSnapshot truth,
    required FallbackModeSnapshot fallback,
    required PerformanceCenterSnapshot performance,
  }) {
    return <ConfidenceDecayEvidenceRow>[
      ConfidenceDecayEvidenceRow(
        label: 'Recovery ETA',
        value: '${eta.commandScore}/100',
        source: 'Confidence Recovery ETA',
        contextLabel: 'Baseline for how reversible the current decay still is',
        accent: const Color(0xFF22C55E),
      ),
      ConfidenceDecayEvidenceRow(
        label: 'Truth layer',
        value: '${truth.commandScore}/100',
        source: 'Data Truth',
        contextLabel: 'Lower truth depth usually accelerates confidence decay',
        accent: const Color(0xFF38BDF8),
      ),
      ConfidenceDecayEvidenceRow(
        label: 'Fallback drag',
        value: '${100 - fallback.commandScore}/100',
        source: 'Fallback Mode Orchestrator',
        contextLabel:
            'Heavier fallback means more fragility if nothing changes',
        accent: const Color(0xFFF59E0B),
      ),
      ConfidenceDecayEvidenceRow(
        label: 'Adaptive room',
        value: '${performance.bodyEnergy}/100',
        source: 'Performance sync',
        contextLabel: 'More adaptive room slows the speed of confidence loss',
        accent: const Color(0xFF14B8A6),
      ),
    ];
  }

  int _shortDecay(
    DataTruthSnapshot truth,
    FallbackModeSnapshot fallback,
    PerformanceCenterSnapshot performance,
  ) {
    return (((100 - truth.commandScore) * 0.42) +
            ((100 - fallback.commandScore) * 0.34) +
            ((100 - performance.bodyEnergy) * 0.24))
        .round()
        .clamp(0, 100);
  }

  int _overnightDecay(
    DataTruthSnapshot truth,
    FallbackModeSnapshot fallback,
    ConfidenceRecoveryEtaSnapshot eta,
  ) {
    return (((100 - truth.commandScore) * 0.28) +
            ((100 - fallback.commandScore) * 0.38) +
            ((100 - eta.commandScore) * 0.34))
        .round()
        .clamp(0, 100);
  }

  int _nextDayDecay(
    FallbackModeSnapshot fallback,
    PerformanceCenterSnapshot performance,
    ConfidenceRecoveryEtaSnapshot eta,
  ) {
    return (((100 - fallback.commandScore) * 0.36) +
            ((100 - performance.loadAlignment) * 0.24) +
            ((100 - performance.fuelScore) * 0.18) +
            ((100 - eta.commandScore) * 0.22))
        .round()
        .clamp(0, 100);
  }

  Color _accentForDecay(int decay) {
    if (decay <= 28) {
      return const Color(0xFF22C55E);
    }
    if (decay <= 46) {
      return const Color(0xFFF59E0B);
    }
    return const Color(0xFFEF4444);
  }
}
