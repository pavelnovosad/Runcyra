import 'package:flutter/material.dart';

import '../../models/confidence_decay_radar_models.dart';
import '../../models/confidence_preservation_models.dart';
import '../../models/confidence_recovery_eta_models.dart';
import '../../models/data_truth_models.dart';
import '../../models/performance_center_snapshot.dart';
import '../../models/user_profile.dart';
import '../performance/performance_center_service.dart';
import '../truth/data_truth_service.dart';
import 'confidence_decay_radar_service.dart';
import 'confidence_recovery_eta_service.dart';

class ConfidencePreservationService {
  ConfidencePreservationService({
    ConfidenceDecayRadarService? confidenceDecayRadarService,
    ConfidenceRecoveryEtaService? confidenceRecoveryEtaService,
    DataTruthService? dataTruthService,
    PerformanceCenterService? performanceCenterService,
  }) : _confidenceDecayRadarService =
           confidenceDecayRadarService ?? ConfidenceDecayRadarService(),
       _confidenceRecoveryEtaService =
           confidenceRecoveryEtaService ?? ConfidenceRecoveryEtaService(),
       _dataTruthService = dataTruthService ?? DataTruthService(),
       _performanceCenterService =
           performanceCenterService ?? PerformanceCenterService();

  final ConfidenceDecayRadarService _confidenceDecayRadarService;
  final ConfidenceRecoveryEtaService _confidenceRecoveryEtaService;
  final DataTruthService _dataTruthService;
  final PerformanceCenterService _performanceCenterService;

  Future<ConfidencePreservationSnapshot> build({
    required UserProfile profile,
  }) async {
    final decay = await _confidenceDecayRadarService.build(profile: profile);
    final eta = await _confidenceRecoveryEtaService.build(profile: profile);
    final truth = await _dataTruthService.build(profile: profile);
    final performance = await _performanceCenterService.build(profile: profile);

    final stabilityWindow = _stabilityWindow(
      decay: decay,
      eta: eta,
      truth: truth,
    );
    final preservationLeverage = _preservationLeverage(
      performance: performance,
      eta: eta,
      truth: truth,
    );
    final decayResistance = _decayResistance(
      decay: decay,
      performance: performance,
    );
    final score =
        ((stabilityWindow * 0.30) +
                (preservationLeverage * 0.28) +
                (decayResistance * 0.22) +
                (truth.commandScore * 0.20))
            .round()
            .clamp(0, 100);

    return ConfidencePreservationSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Preservation Strong'
          : score >= 68
          ? 'Preservation Usable'
          : 'Preservation Thin',
      commandSummary:
          'This layer is stronger than a simple risk warning because it converts confidence decay into a concrete preservation plan that keeps decision quality alive longer.',
      metrics: _buildMetrics(
        stabilityWindow: stabilityWindow,
        preservationLeverage: preservationLeverage,
        decayResistance: decayResistance,
        truth: truth,
      ),
      actions: _buildActions(
        decay: decay,
        eta: eta,
        performance: performance,
        truth: truth,
      ),
      evidence: _buildEvidence(
        decay: decay,
        eta: eta,
        performance: performance,
        truth: truth,
      ),
    );
  }

  List<ConfidencePreservationMetric> _buildMetrics({
    required int stabilityWindow,
    required int preservationLeverage,
    required int decayResistance,
    required DataTruthSnapshot truth,
  }) {
    return <ConfidencePreservationMetric>[
      ConfidencePreservationMetric(
        label: 'Stability window',
        value: '$stabilityWindow',
        unit: '/100',
        status: stabilityWindow >= 76
            ? 'Protected'
            : stabilityWindow >= 60
            ? 'Watch'
            : 'Fragile',
        summary:
            'How long the current evidence stack can stay decision-grade if the right protective moves happen now.',
        progress: stabilityWindow / 100,
        accent: const Color(0xFF22C55E),
      ),
      ConfidencePreservationMetric(
        label: 'Preservation leverage',
        value: '$preservationLeverage',
        unit: '/100',
        status: preservationLeverage >= 76
            ? 'High'
            : preservationLeverage >= 60
            ? 'Usable'
            : 'Low',
        summary:
            'How much benefit the next small protective action can buy before confidence starts decaying.',
        progress: preservationLeverage / 100,
        accent: const Color(0xFF14B8A6),
      ),
      ConfidencePreservationMetric(
        label: 'Decay resistance',
        value: '$decayResistance',
        unit: '/100',
        status: decayResistance >= 76
            ? 'Resilient'
            : decayResistance >= 60
            ? 'Moderate'
            : 'Brittle',
        summary:
            'How resistant the current system is to losing confidence when no new signal arrives immediately.',
        progress: decayResistance / 100,
        accent: const Color(0xFFF59E0B),
      ),
      ConfidencePreservationMetric(
        label: 'Truth floor',
        value: '${truth.commandScore}',
        unit: '/100',
        status: truth.commandLabel,
        summary:
            'Preservation should stay conservative when the underlying truth floor is already soft.',
        progress: truth.commandScore / 100,
        accent: const Color(0xFF38BDF8),
      ),
    ];
  }

  List<ConfidencePreservationAction> _buildActions({
    required ConfidenceDecayRadarSnapshot decay,
    required ConfidenceRecoveryEtaSnapshot eta,
    required PerformanceCenterSnapshot performance,
    required DataTruthSnapshot truth,
  }) {
    final actions = <ConfidencePreservationAction>[
      _action(
        title: 'Freeze unnecessary branching',
        priority: decay.commandScore < 70 ? 92 : 64,
        triggerLabel:
            '${decay.commandScore}/100 decay control • ${truth.commandScore}/100 truth',
        protectionLabel:
            'Stop adding optional decisions until the core evidence stack stabilizes.',
        actionLabel: decay.commandScore < 70
            ? 'Reduce the number of decisions the day has to support right now'
            : 'Keep this ready if the stack starts slipping',
      ),
      _action(
        title: 'Protect the next clean sync window',
        priority: eta.commandScore < 76 ? 88 : 60,
        triggerLabel:
            '${eta.commandScore}/100 ETA • ${performance.bodyEnergy}/100 body energy',
        protectionLabel:
            'Keep the body and schedule clean enough that the next sync cycle actually improves the stack.',
        actionLabel: eta.commandScore < 76
            ? 'Prioritize sleep, low friction, and avoid noisy late inputs'
            : 'Maintain a clean runway into the next sync checkpoint',
      ),
      _action(
        title: 'Close interpretation gaps',
        priority: performance.fuelScore < 70 ? 82 : 54,
        triggerLabel:
            '${performance.fuelScore}/100 fuel • ${performance.loadAlignment}/100 load match',
        protectionLabel:
            'Remove the most common ambiguity source so confidence does not decay from misreading fatigue.',
        actionLabel: performance.fuelScore < 70
            ? 'Close the biggest fuel or hydration gap before re-reading readiness'
            : 'Only tighten this if decay pressure rises',
      ),
    ];

    actions.sort((a, b) => b.progress.compareTo(a.progress));
    return actions;
  }

  ConfidencePreservationAction _action({
    required String title,
    required int priority,
    required String triggerLabel,
    required String protectionLabel,
    required String actionLabel,
  }) {
    return ConfidencePreservationAction(
      title: title,
      priorityLabel: '$priority/100 preservation priority',
      triggerLabel: triggerLabel,
      protectionLabel: protectionLabel,
      actionLabel: actionLabel,
      whyItMatters:
          'This matters because protecting confidence early is cheaper than rebuilding it after it has already decayed.',
      accent: _accentForPriority(priority),
      progress: priority / 100,
    );
  }

  List<ConfidencePreservationEvidenceRow> _buildEvidence({
    required ConfidenceDecayRadarSnapshot decay,
    required ConfidenceRecoveryEtaSnapshot eta,
    required PerformanceCenterSnapshot performance,
    required DataTruthSnapshot truth,
  }) {
    return <ConfidencePreservationEvidenceRow>[
      ConfidencePreservationEvidenceRow(
        label: 'Decay radar',
        value: '${decay.commandScore}/100',
        source: 'Confidence Decay Radar',
        contextLabel: 'Shows the price of waiting if nothing changes',
        accent: const Color(0xFFEF4444),
      ),
      ConfidencePreservationEvidenceRow(
        label: 'Recovery ETA',
        value: '${eta.commandScore}/100',
        source: 'Confidence Recovery ETA',
        contextLabel: 'Defines how quickly confidence can still be recovered',
        accent: const Color(0xFF22C55E),
      ),
      ConfidencePreservationEvidenceRow(
        label: 'Adaptive room',
        value: '${performance.bodyEnergy}/100',
        source: 'Performance sync',
        contextLabel:
            'Higher adaptive room increases how long confidence can be preserved cleanly',
        accent: const Color(0xFF14B8A6),
      ),
      ConfidencePreservationEvidenceRow(
        label: 'Truth floor',
        value: '${truth.commandScore}/100',
        source: 'Data Truth',
        contextLabel:
            'Lower truth depth reduces how long the system can stay stable without refresh',
        accent: const Color(0xFF38BDF8),
      ),
    ];
  }

  int _stabilityWindow({
    required ConfidenceDecayRadarSnapshot decay,
    required ConfidenceRecoveryEtaSnapshot eta,
    required DataTruthSnapshot truth,
  }) {
    return (((100 - (100 - decay.commandScore)) * 0.42) +
            (eta.commandScore * 0.34) +
            (truth.commandScore * 0.24))
        .round()
        .clamp(0, 100);
  }

  int _preservationLeverage({
    required PerformanceCenterSnapshot performance,
    required ConfidenceRecoveryEtaSnapshot eta,
    required DataTruthSnapshot truth,
  }) {
    return ((eta.commandScore * 0.34) +
            (performance.bodyEnergy * 0.24) +
            (performance.fuelScore * 0.22) +
            (truth.commandScore * 0.20))
        .round()
        .clamp(0, 100);
  }

  int _decayResistance({
    required ConfidenceDecayRadarSnapshot decay,
    required PerformanceCenterSnapshot performance,
  }) {
    return (((100 - (100 - decay.commandScore)) * 0.46) +
            (performance.bodyEnergy * 0.30) +
            (performance.loadAlignment * 0.24))
        .round()
        .clamp(0, 100);
  }

  Color _accentForPriority(int priority) {
    if (priority >= 76) {
      return const Color(0xFF22C55E);
    }
    if (priority >= 60) {
      return const Color(0xFFF59E0B);
    }
    return const Color(0xFF64748B);
  }
}
