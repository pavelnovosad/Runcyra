import 'package:flutter/material.dart';

import '../../models/data_truth_models.dart';
import '../../models/evidence_sufficiency_models.dart';
import '../../models/fallback_mode_models.dart';
import '../../models/habit_models.dart';
import '../../models/performance_center_snapshot.dart';
import '../../models/signal_acquisition_models.dart';
import '../../models/user_profile.dart';
import '../habits/habit_service.dart';
import '../performance/performance_center_service.dart';
import '../truth/data_truth_service.dart';
import 'evidence_sufficiency_service.dart';
import 'fallback_mode_service.dart';

class SignalAcquisitionService {
  SignalAcquisitionService({
    DataTruthService? dataTruthService,
    EvidenceSufficiencyService? evidenceSufficiencyService,
    FallbackModeService? fallbackModeService,
    PerformanceCenterService? performanceCenterService,
    HabitService? habitService,
  }) : _dataTruthService = dataTruthService ?? DataTruthService(),
       _evidenceSufficiencyService =
           evidenceSufficiencyService ?? EvidenceSufficiencyService(),
       _fallbackModeService = fallbackModeService ?? FallbackModeService(),
       _performanceCenterService =
           performanceCenterService ?? PerformanceCenterService(),
       _habitService = habitService ?? HabitService();

  final DataTruthService _dataTruthService;
  final EvidenceSufficiencyService _evidenceSufficiencyService;
  final FallbackModeService _fallbackModeService;
  final PerformanceCenterService _performanceCenterService;
  final HabitService _habitService;

  Future<SignalAcquisitionSnapshot> build({
    required UserProfile profile,
  }) async {
    final truth = await _dataTruthService.build(profile: profile);
    final sufficiency = await _evidenceSufficiencyService.build(
      profile: profile,
    );
    final fallback = await _fallbackModeService.build(profile: profile);
    final performance = await _performanceCenterService.build(profile: profile);
    final habits = await _habitService.getDashboardSnapshot();
    final latestCheckIn = habits.latestCheckIn;

    final recencyRecovery = _recencyRecovery(latestCheckIn);
    final syncRecovery = _syncRecovery(truth, performance);
    final recoveryVelocity = _recoveryVelocity(
      truth: truth,
      sufficiency: sufficiency,
      fallback: fallback,
    );
    final score =
        ((recencyRecovery * 0.28) +
                (syncRecovery * 0.28) +
                (recoveryVelocity * 0.24) +
                ((100 - fallback.commandScore) * 0.20))
            .round()
            .clamp(0, 100);

    return SignalAcquisitionSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Acquisition Path Clear'
          : score >= 68
          ? 'Acquisition Path Usable'
          : 'Acquisition Needed',
      commandSummary:
          'This layer is stronger than a generic sync warning because it shows the minimum next data moves that will restore decision quality fastest.',
      metrics: _buildMetrics(
        recencyRecovery: recencyRecovery,
        syncRecovery: syncRecovery,
        recoveryVelocity: recoveryVelocity,
        fallback: fallback,
      ),
      steps: _buildSteps(
        truth: truth,
        performance: performance,
        latestCheckIn: latestCheckIn,
      ),
      evidence: _buildEvidence(
        truth: truth,
        sufficiency: sufficiency,
        fallback: fallback,
        latestCheckIn: latestCheckIn,
      ),
    );
  }

  List<SignalAcquisitionMetric> _buildMetrics({
    required int recencyRecovery,
    required int syncRecovery,
    required int recoveryVelocity,
    required FallbackModeSnapshot fallback,
  }) {
    return <SignalAcquisitionMetric>[
      SignalAcquisitionMetric(
        label: 'Recency recovery',
        value: '$recencyRecovery',
        unit: '/100',
        status: recencyRecovery >= 76
            ? 'Fresh path'
            : recencyRecovery >= 60
            ? 'Usable'
            : 'Stale',
        summary:
            'How quickly the system can recover freshness from new self-report and near-term logs.',
        progress: recencyRecovery / 100,
        accent: const Color(0xFF22C55E),
      ),
      SignalAcquisitionMetric(
        label: 'Sync recovery',
        value: '$syncRecovery',
        unit: '/100',
        status: syncRecovery >= 76
            ? 'Recoverable'
            : syncRecovery >= 60
            ? 'Partial'
            : 'Thin',
        summary:
            'How much the synced health layer can be improved from the next clean platform refresh.',
        progress: syncRecovery / 100,
        accent: const Color(0xFF38BDF8),
      ),
      SignalAcquisitionMetric(
        label: 'Recovery velocity',
        value: '$recoveryVelocity',
        unit: '/100',
        status: recoveryVelocity >= 76
            ? 'Fast'
            : recoveryVelocity >= 60
            ? 'Moderate'
            : 'Slow',
        summary:
            'How quickly the evidence stack can move back into high-confidence territory if the next steps are completed.',
        progress: recoveryVelocity / 100,
        accent: const Color(0xFF14B8A6),
      ),
      SignalAcquisitionMetric(
        label: 'Fallback pressure',
        value: '${100 - fallback.commandScore}',
        unit: '/100',
        status: fallback.commandScore >= 76
            ? 'Low'
            : fallback.commandScore >= 60
            ? 'Watch'
            : 'High',
        summary:
            'The weaker the fallback posture, the more urgent the next evidence-acquisition step becomes.',
        progress: (100 - fallback.commandScore) / 100,
        accent: const Color(0xFFF59E0B),
      ),
    ];
  }

  List<SignalAcquisitionStep> _buildSteps({
    required DataTruthSnapshot truth,
    required PerformanceCenterSnapshot performance,
    required RecoveryCheckIn? latestCheckIn,
  }) {
    final checkInFreshness = _checkInFreshness(latestCheckIn);
    final needsCheckIn = latestCheckIn == null || checkInFreshness < 70;
    final steps = <SignalAcquisitionStep>[
      SignalAcquisitionStep(
        title: 'Refresh recovery check-in',
        priorityLabel: needsCheckIn ? 'Priority #1' : 'Support step',
        sourceLabel: latestCheckIn == null
            ? 'No recent self-report'
            : '$checkInFreshness/100 freshness',
        impactLabel: needsCheckIn
            ? 'Fastest way to restore subjective recency and conflict clarity'
            : 'Keeps the subjective layer current',
        actionLabel: needsCheckIn
            ? 'Log fresh energy, mood, stress, soreness, and sleep quality now'
            : 'Refresh only if how you feel has materially changed',
        whyItMatters:
            'A fresh check-in is the cheapest way to stop stale subjective data from poisoning trust and sufficiency.',
        accent: needsCheckIn
            ? const Color(0xFF22C55E)
            : const Color(0xFF64748B),
        progress: needsCheckIn ? 0.92 : 0.52,
      ),
      SignalAcquisitionStep(
        title: 'Wait for next clean health sync',
        priorityLabel: truth.commandScore < 76 ? 'Priority #2' : 'Monitor',
        sourceLabel:
            '${truth.commandScore}/100 truth • ${performance.wellnessSnapshot.confidence.score}/100 sync confidence',
        impactLabel: truth.commandScore < 76
            ? 'Restores the physiology floor behind all deeper decisions'
            : 'Main sync layer is already acceptable',
        actionLabel: truth.commandScore < 76
            ? 'Let the next valid sleep/HRV/resting HR sync land before escalating'
            : 'No special wait needed unless the next-day picture changes',
        whyItMatters:
            'Without a clean sync, the app should resist over-upgrading confidence even if the plan looks attractive.',
        accent: truth.commandScore < 76
            ? const Color(0xFF38BDF8)
            : const Color(0xFF64748B),
        progress: truth.commandScore < 76 ? 0.86 : 0.50,
      ),
      SignalAcquisitionStep(
        title: 'Complete fuel and hydration logging',
        priorityLabel: performance.fuelScore < 70 ? 'Priority #3' : 'Optional',
        sourceLabel:
            '${performance.fuelScore}/100 fuel • ${(performance.hydrationProgress * 100).round()}% hydration',
        impactLabel: performance.fuelScore < 70
            ? 'Improves interpretability of energy and recovery friction'
            : 'Mostly supportive when the fuel layer is already stable',
        actionLabel: performance.fuelScore < 70
            ? 'Close the biggest meal or hydration gaps before re-reading performance state'
            : 'Only log more if energy interpretation still feels ambiguous',
        whyItMatters:
            'Thin nutrition logging makes fatigue harder to distinguish from under-fueling, which weakens downstream decisions.',
        accent: performance.fuelScore < 70
            ? const Color(0xFF14B8A6)
            : const Color(0xFF64748B),
        progress: performance.fuelScore < 70 ? 0.78 : 0.44,
      ),
    ];

    steps.sort((a, b) => b.progress.compareTo(a.progress));
    return steps;
  }

  List<SignalAcquisitionEvidenceRow> _buildEvidence({
    required DataTruthSnapshot truth,
    required EvidenceSufficiencySnapshot sufficiency,
    required FallbackModeSnapshot fallback,
    required RecoveryCheckIn? latestCheckIn,
  }) {
    return <SignalAcquisitionEvidenceRow>[
      SignalAcquisitionEvidenceRow(
        label: 'Truth layer',
        value: '${truth.commandScore}/100',
        source: 'Data Truth',
        contextLabel: 'Shows how much synced physiology is currently usable',
        accent: const Color(0xFF38BDF8),
      ),
      SignalAcquisitionEvidenceRow(
        label: 'Evidence gate',
        value: '${sufficiency.commandScore}/100',
        source: 'Evidence Sufficiency Gate',
        contextLabel:
            'Defines how much of the current plan is genuinely supported',
        accent: const Color(0xFF22C55E),
      ),
      SignalAcquisitionEvidenceRow(
        label: 'Fallback pressure',
        value: '${100 - fallback.commandScore}/100',
        source: 'Fallback Mode Orchestrator',
        contextLabel:
            'Higher fallback pressure raises the urgency of the next data step',
        accent: const Color(0xFFF59E0B),
      ),
      SignalAcquisitionEvidenceRow(
        label: 'Check-in freshness',
        value: '${_checkInFreshness(latestCheckIn)}/100',
        source: 'Recovery Check-in log',
        contextLabel:
            'Freshness defines how heavily subjective state can still count',
        accent: const Color(0xFF14B8A6),
      ),
    ];
  }

  int _recencyRecovery(RecoveryCheckIn? latestCheckIn) {
    final freshness = _checkInFreshness(latestCheckIn);
    return ((freshness * 0.72) + (latestCheckIn == null ? 8 : 22))
        .round()
        .clamp(0, 100);
  }

  int _syncRecovery(
    DataTruthSnapshot truth,
    PerformanceCenterSnapshot performance,
  ) {
    return ((truth.commandScore * 0.64) +
            (performance.wellnessSnapshot.confidence.score * 0.24) +
            (performance.connectedSources.clamp(0, 4) / 4 * 100 * 0.12))
        .round()
        .clamp(0, 100);
  }

  int _recoveryVelocity({
    required DataTruthSnapshot truth,
    required EvidenceSufficiencySnapshot sufficiency,
    required FallbackModeSnapshot fallback,
  }) {
    return ((truth.commandScore * 0.36) +
            (sufficiency.commandScore * 0.38) +
            (fallback.commandScore * 0.26))
        .round()
        .clamp(0, 100);
  }

  int _checkInFreshness(RecoveryCheckIn? latestCheckIn) {
    if (latestCheckIn == null) {
      return 20;
    }
    final days = DateTime.now().difference(latestCheckIn.date).inDays;
    return (100 - days * 18).clamp(24, 100);
  }
}
