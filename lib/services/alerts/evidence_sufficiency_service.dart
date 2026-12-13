import 'package:flutter/material.dart';

import '../../models/data_truth_models.dart';
import '../../models/evidence_sufficiency_models.dart';
import '../../models/habit_models.dart';
import '../../models/performance_center_snapshot.dart';
import '../../models/trust_arbitration_models.dart';
import '../../models/user_profile.dart';
import '../habits/habit_service.dart';
import '../performance/performance_center_service.dart';
import '../truth/data_truth_service.dart';
import 'trust_arbitration_service.dart';

class EvidenceSufficiencyService {
  EvidenceSufficiencyService({
    DataTruthService? dataTruthService,
    TrustArbitrationService? trustArbitrationService,
    PerformanceCenterService? performanceCenterService,
    HabitService? habitService,
  }) : _dataTruthService = dataTruthService ?? DataTruthService(),
       _trustArbitrationService =
           trustArbitrationService ?? TrustArbitrationService(),
       _performanceCenterService =
           performanceCenterService ?? PerformanceCenterService(),
       _habitService = habitService ?? HabitService();

  final DataTruthService _dataTruthService;
  final TrustArbitrationService _trustArbitrationService;
  final PerformanceCenterService _performanceCenterService;
  final HabitService _habitService;

  Future<EvidenceSufficiencySnapshot> build({
    required UserProfile profile,
  }) async {
    final truth = await _dataTruthService.build(profile: profile);
    final trust = await _trustArbitrationService.build(profile: profile);
    final performance = await _performanceCenterService.build(profile: profile);
    final habits = await _habitService.getDashboardSnapshot();
    final latestCheckIn = habits.latestCheckIn;

    final coverageDensity = _coverageDensity(
      truth: truth,
      performance: performance,
    );
    final recencySupport = _recencySupport(latestCheckIn);
    final decisionClearance = _decisionClearance(
      truth: truth,
      trust: trust,
      recencySupport: recencySupport,
    );
    final score =
        ((coverageDensity * 0.28) +
                (recencySupport * 0.22) +
                (decisionClearance * 0.30) +
                (truth.commandScore * 0.20))
            .round()
            .clamp(0, 100);

    return EvidenceSufficiencySnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Evidence Sufficient'
          : score >= 68
          ? 'Evidence Guarded'
          : 'Evidence Thin',
      commandSummary:
          'This layer is stronger than a confidence badge because it decides whether the current evidence is actually sufficient for a full move, a guarded move, or a deliberate hold.',
      metrics: _buildMetrics(
        coverageDensity: coverageDensity,
        recencySupport: recencySupport,
        decisionClearance: decisionClearance,
        truth: truth,
      ),
      gates: _buildGates(
        truth: truth,
        trust: trust,
        performance: performance,
        recencySupport: recencySupport,
      ),
      evidence: _buildEvidence(
        truth: truth,
        trust: trust,
        performance: performance,
        recencySupport: recencySupport,
      ),
    );
  }

  List<EvidenceSufficiencyMetric> _buildMetrics({
    required int coverageDensity,
    required int recencySupport,
    required int decisionClearance,
    required DataTruthSnapshot truth,
  }) {
    return <EvidenceSufficiencyMetric>[
      EvidenceSufficiencyMetric(
        label: 'Coverage density',
        value: '$coverageDensity',
        unit: '/100',
        status: coverageDensity >= 76
            ? 'Dense'
            : coverageDensity >= 60
            ? 'Usable'
            : 'Sparse',
        summary:
            'How much real synced coverage is available across the signals that currently matter.',
        progress: coverageDensity / 100,
        accent: const Color(0xFF38BDF8),
      ),
      EvidenceSufficiencyMetric(
        label: 'Recency support',
        value: '$recencySupport',
        unit: '/100',
        status: recencySupport >= 76
            ? 'Fresh'
            : recencySupport >= 60
            ? 'Acceptable'
            : 'Aging',
        summary:
            'Whether the latest logs and subjective inputs are still fresh enough to support a live decision.',
        progress: recencySupport / 100,
        accent: const Color(0xFF22C55E),
      ),
      EvidenceSufficiencyMetric(
        label: 'Decision clearance',
        value: '$decisionClearance',
        unit: '/100',
        status: decisionClearance >= 76
            ? 'Clear'
            : decisionClearance >= 60
            ? 'Guarded'
            : 'Blocked',
        summary:
            'Whether the current evidence is clean enough to justify decisive action instead of a cautious hold.',
        progress: decisionClearance / 100,
        accent: const Color(0xFFF59E0B),
      ),
      EvidenceSufficiencyMetric(
        label: 'Truth floor',
        value: '${truth.commandScore}',
        unit: '/100',
        status: truth.commandLabel,
        summary:
            'No gate should go fully open if the underlying truth layer is still thin.',
        progress: truth.commandScore / 100,
        accent: const Color(0xFFEF4444),
      ),
    ];
  }

  List<EvidenceSufficiencyGate> _buildGates({
    required DataTruthSnapshot truth,
    required TrustArbitrationSnapshot trust,
    required PerformanceCenterSnapshot performance,
    required int recencySupport,
  }) {
    final trainingGate =
        ((truth.commandScore * 0.34) +
                (trust.commandScore * 0.34) +
                (performance.loadAlignment * 0.18) +
                (recencySupport * 0.14))
            .round()
            .clamp(0, 100);
    final recoveryGate =
        ((truth.commandScore * 0.36) +
                (trust.commandScore * 0.24) +
                (performance.wellnessSnapshot.confidence.score * 0.24) +
                (recencySupport * 0.16))
            .round()
            .clamp(0, 100);
    final fuelGate =
        ((truth.commandScore * 0.28) +
                (trust.commandScore * 0.22) +
                (performance.fuelScore * 0.32) +
                (recencySupport * 0.18))
            .round()
            .clamp(0, 100);

    return <EvidenceSufficiencyGate>[
      _gate(
        title: 'Training move gate',
        gate: trainingGate,
        evidenceLabel:
            '${performance.loadAlignment}/100 load match • ${trust.commandScore}/100 trust',
        riskLabel: trainingGate >= 76
            ? 'Evidence is strong enough for a clean training decision'
            : trainingGate >= 60
            ? 'A guarded training move is supported, but not a maximal one'
            : 'Too much uncertainty for a strong training push',
        actionLabel: trainingGate >= 76
            ? 'Execute the planned training move'
            : trainingGate >= 60
            ? 'Use reduced dose or stronger guardrails'
            : 'Hold or collect more data first',
      ),
      _gate(
        title: 'Recovery correction gate',
        gate: recoveryGate,
        evidenceLabel:
            '${performance.wellnessSnapshot.confidence.score}/100 synced confidence • $recencySupport/100 recency',
        riskLabel: recoveryGate >= 76
            ? 'Recovery intervention is well-supported by the current evidence'
            : recoveryGate >= 60
            ? 'Recovery plan is plausible, but still needs caution'
            : 'There is not enough clean evidence to make a hard recovery call',
        actionLabel: recoveryGate >= 76
            ? 'Trust the recovery correction'
            : recoveryGate >= 60
            ? 'Use the correction, but re-check soon'
            : 'Wait for better sync or fresher logs',
      ),
      _gate(
        title: 'Fuel adjustment gate',
        gate: fuelGate,
        evidenceLabel:
            '${performance.fuelScore}/100 fuel • ${truth.commandScore}/100 truth',
        riskLabel: fuelGate >= 76
            ? 'Fuel changes are backed by enough evidence to act cleanly'
            : fuelGate >= 60
            ? 'Fuel adjustment is directionally supported, but not fully locked'
            : 'Fuel recommendation is too underpowered to push aggressively',
        actionLabel: fuelGate >= 76
            ? 'Commit to the full fuel adjustment'
            : fuelGate >= 60
            ? 'Make a smaller correction and observe'
            : 'Hold the larger adjustment until evidence improves',
      ),
    ]..sort((a, b) => b.progress.compareTo(a.progress));
  }

  EvidenceSufficiencyGate _gate({
    required String title,
    required int gate,
    required String evidenceLabel,
    required String riskLabel,
    required String actionLabel,
  }) {
    return EvidenceSufficiencyGate(
      title: title,
      gateLabel: gate >= 76
          ? '$gate/100 gate open'
          : gate >= 60
          ? '$gate/100 guarded'
          : '$gate/100 hold bias',
      evidenceLabel: evidenceLabel,
      riskLabel: riskLabel,
      actionLabel: actionLabel,
      whyItMatters:
          'This matters because great decision systems should know when there is enough evidence to act and when acting hard would just be fake precision.',
      accent: _accentForGate(gate),
      progress: gate / 100,
    );
  }

  List<EvidenceSufficiencyRow> _buildEvidence({
    required DataTruthSnapshot truth,
    required TrustArbitrationSnapshot trust,
    required PerformanceCenterSnapshot performance,
    required int recencySupport,
  }) {
    return <EvidenceSufficiencyRow>[
      EvidenceSufficiencyRow(
        label: 'Truth layer',
        value: '${truth.commandScore}/100',
        source: 'Data Truth',
        contextLabel: 'Global coverage and live-sync floor',
        accent: const Color(0xFF38BDF8),
      ),
      EvidenceSufficiencyRow(
        label: 'Trust order',
        value: '${trust.commandScore}/100',
        source: 'Trust Arbitration',
        contextLabel: 'How clearly the current signals can be ranked',
        accent: const Color(0xFF22C55E),
      ),
      EvidenceSufficiencyRow(
        label: 'Recency support',
        value: '$recencySupport/100',
        source: 'Recovery Check-in freshness',
        contextLabel:
            'Whether subjective evidence is still fresh enough to count heavily',
        accent: const Color(0xFFF59E0B),
      ),
      EvidenceSufficiencyRow(
        label: 'Sync confidence',
        value: '${performance.wellnessSnapshot.confidence.score}/100',
        source: 'Wellness sync',
        contextLabel: 'Core confidence in the current physiology stack',
        accent: const Color(0xFFEF4444),
      ),
    ];
  }

  int _coverageDensity({
    required DataTruthSnapshot truth,
    required PerformanceCenterSnapshot performance,
  }) {
    return ((truth.commandScore * 0.64) +
            (performance.wellnessSnapshot.confidence.score * 0.20) +
            (performance.connectedSources.clamp(0, 4) / 4 * 100 * 0.16))
        .round()
        .clamp(0, 100);
  }

  int _recencySupport(RecoveryCheckIn? latestCheckIn) {
    if (latestCheckIn == null) {
      return 24;
    }
    final days = DateTime.now().difference(latestCheckIn.date).inDays;
    return (100 - days * 18).clamp(24, 100);
  }

  int _decisionClearance({
    required DataTruthSnapshot truth,
    required TrustArbitrationSnapshot trust,
    required int recencySupport,
  }) {
    return ((truth.commandScore * 0.42) +
            (trust.commandScore * 0.38) +
            (recencySupport * 0.20))
        .round()
        .clamp(0, 100);
  }

  Color _accentForGate(int gate) {
    if (gate >= 76) {
      return const Color(0xFF22C55E);
    }
    if (gate >= 60) {
      return const Color(0xFFF59E0B);
    }
    return const Color(0xFFEF4444);
  }
}
